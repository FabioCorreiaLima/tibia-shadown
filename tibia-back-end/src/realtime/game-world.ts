import { AppError } from "../shared/errors.js";
import type { Player } from "../modules/players/player.types.js";
import type { LootPlan } from "../modules/inventory/player-items.service.js";
import type { StageService } from "../modules/stages/stage.service.js";
import { settleRun } from "../modules/stages/stage-run.js";
import { insideWall, pathBlocked } from "./town-map.js";
import type { GuildRepository } from "../modules/guilds/guild.repository.js";
import type { Anim, ChatChannel, ClientMessage, Direction, PublicPlayer, ServerMessage } from "./protocol.js";
import { RateWindow, cleanChatText } from "./rate-window.js";
import { WORLD_RULES, type WorldRules } from "./world-rules.js";
import { WorldRaid, type RaidEnd } from "./world-raid.js";

/** Pays one helper of a finished invasion; `ref` keeps it to once per invasion. */
export type RaidPay = (playerId: number, gold: number, gems: number, ref: string) =>
  Promise<{ goldBalance: number | null; gemsBalance: number | null }>;

/** Fights a ranked duel the challenged character accepted; throws an AppError when it can't happen. */
export type DuelRunner = (challengerId: number, opponentId: number) =>
  Promise<{ winnerId: number | null; challenger: { name: string }; opponent: { name: string } } & Record<string, unknown>>;

/** The socket as the world sees it: something to send to and to close. */
export interface Connection {
  send(message: ServerMessage): void;
  close(code: number, reason: string): void;
}

export const TOWN = "town";
const stageRoom = (stageId: string) => `stage:${stageId}`;

interface Session {
  id: number;
  accountId: number;
  name: string;
  vocation: string;
  /** Outfit worn (home_outfit key; "" for the adventurer's outfit). */
  outfit: string;
  level: number;
  conn: Connection;
  room: string;
  x: number;
  y: number;
  dir: Direction;
  anim: Anim;
  lastMoveAt: number;
  moves: RateWindow;
  chat: RateWindow;
  portal: RateWindow;
  raidHits: RateWindow;
  duelInvites: RateWindow;
  dueling: boolean;
  departing: boolean;
  guild: { id: number; name: string } | null;
  stage: { id: string; enteredAt: number; danger: number; loot: LootPlan | null } | null;
  busy: boolean;
}

/**
 * The shared online world. The server owns every position: the game says
 * where it wants to go, and the world accepts it only when it is reachable
 * at walking or dashing speed inside the map. Stage times are measured here,
 * not by the game. Knows nothing about sockets, so it can be tested alone.
 */
export class GameWorld {
  private readonly sessions = new Map<number, Session>();
  private timer: NodeJS.Timeout | null = null;
  /** Open ranked duel invites, by the character who was challenged. */
  private readonly duelInvites = new Map<number, { from: number; expiresAt: number }>();

  constructor(
    private readonly stages: StageService,
    private readonly now: () => number = Date.now,
    readonly rules: WorldRules = WORLD_RULES,
    private readonly guilds: GuildRepository | null = null,
    private readonly raidPay: RaidPay | null = null,
    readonly raid: WorldRaid = new WorldRaid(),
    private readonly duels: DuelRunner | null = null,
  ) {}

  start() {
    if (this.timer) return;
    this.timer = setInterval(() => this.tick(), 1000 / this.rules.tickRate);
    this.timer.unref();
  }

  stop() {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
    for (const s of this.sessions.values()) s.conn.close(1001, "server stopping");
    this.sessions.clear();
  }

  get connectionCount() {
    return this.sessions.size;
  }

  stats() {
    const rooms: Record<string, number> = {};
    for (const s of this.sessions.values()) rooms[s.room] = (rooms[s.room] ?? 0) + 1;
    return { online: this.sessions.size, rooms };
  }

  isConnected(playerId: number, conn: Connection) {
    return this.sessions.get(playerId)?.conn === conn;
  }

  /** Puts a character in town. A second login of the same character replaces the first. */
  join(player: Player, conn: Connection) {
    const old = this.sessions.get(player.id);
    if (old) {
      this.remove(old);
      old.conn.send({ t: "error", code: "REPLACED", message: "This character connected somewhere else" });
      old.conn.close(4009, "replaced");
    }
    const { town } = this.rules;
    const s: Session = {
      id: player.id,
      accountId: player.accountId,
      name: player.name,
      vocation: player.vocationName ?? "Knight",
      outfit: player.outfitName ?? "",
      level: player.level,
      conn,
      room: TOWN,
      x: town.spawnX,
      y: town.spawnY,
      dir: "down",
      anim: "idle",
      lastMoveAt: this.now(),
      moves: new RateWindow(this.rules.maxMovesPerSecond, 1000),
      chat: new RateWindow(this.rules.chat.burst, this.rules.chat.windowMs),
      portal: new RateWindow(this.rules.portal.burst, this.rules.portal.windowMs),
      raidHits: new RateWindow(this.rules.raidHits.burst, this.rules.raidHits.windowMs),
      duelInvites: new RateWindow(this.rules.duel.burst, this.rules.duel.windowMs),
      dueling: false,
      departing: false,
      guild: null,
      stage: null,
      busy: false,
    };
    this.sessions.set(s.id, s);
    conn.send({ t: "welcome", you: view(s), room: s.room, players: this.others(s), tickRate: this.rules.tickRate });
    this.broadcast(s.room, { t: "joined", player: view(s) }, s.id);
    if (this.raid.active) s.conn.send({ t: "raid_state", ...this.raid.view() });
    void this.loadGuild(s);
  }

  /** Called when the socket closes. Ignores a socket that was already replaced. */
  leave(playerId: number, conn: Connection) {
    const s = this.sessions.get(playerId);
    if (s && s.conn === conn) this.remove(s);
  }

  async handle(playerId: number, message: ClientMessage): Promise<void> {
    const s = this.sessions.get(playerId);
    if (!s) return;
    try {
      switch (message.t) {
        case "move": return this.move(s, message.x, message.y, message.dir, message.anim);
        case "chat": return this.chat(s, message.text, message.channel);
        case "enter_stage": return await this.enterStage(s, message.stageId, message.danger);
        case "leave_stage": return this.leaveStage(s);
        case "stage_result": return await this.stageResult(s, message.cleared, message.kills);
        case "revive": return await this.revive(s);
        case "portal_countdown": return this.portalCountdown(s, message.stageId);
        case "portal_cancel": return this.portalCancel(s);
        case "raid_hit": return this.raidHit(s, message.id);
        case "duel_invite": return this.duelInvite(s, message.to);
        case "duel_answer": return await this.duelAnswer(s, message.from, message.accept);
        case "ping": return s.conn.send({ t: "pong", at: message.at, serverTime: this.now() });
        case "hello": return s.conn.send({ t: "error", code: "ALREADY_IN", message: "Already connected" });
      }
    } catch (err) {
      const e = err instanceof AppError ? err : null;
      s.conn.send({ t: "error", code: e?.code ?? "SERVER_ERROR", message: e?.message ?? "Something went wrong" });
    }
  }

  /** Sends each room the latest positions of everyone in it. */
  tick() {
    this.raidTick();
    this.expireDuelInvites();
    const byRoom = new Map<string, Session[]>();
    for (const s of this.sessions.values()) {
      if (s.room !== TOWN) continue;
      const list = byRoom.get(s.room) ?? [];
      list.push(s);
      byRoom.set(s.room, list);
    }
    for (const list of byRoom.values()) {
      if (list.length < 2) continue;
      const players = list.map(view);
      for (const s of list) s.conn.send({ t: "state", players: players.filter((p) => p.id !== s.id) });
    }
  }

  private move(s: Session, x: number, y: number, dir: Direction, anim: Anim) {
    if (s.room !== TOWN) return;
    const now = this.now();
    if (!s.moves.hit(now)) return;
    const { town, maxSpeed, moveSlack } = this.rules;
    const seconds = Math.min(Math.max((now - s.lastMoveAt) / 1000, 0), 1);
    const reach = maxSpeed * seconds + moveSlack;
    const inside = x >= 0 && y >= 0 && x <= town.width && y <= town.height;
    // Walls are checked on the server too, so a changed client can't walk through them.
    if (!inside || Math.hypot(x - s.x, y - s.y) > reach || insideWall(x, y) || pathBlocked(s.x, s.y, x, y)) {
      s.conn.send({ t: "correction", x: s.x, y: s.y });
      s.lastMoveAt = now;
      return;
    }
    s.x = Math.round(x * 10) / 10;
    s.y = Math.round(y * 10) / 10;
    s.dir = dir;
    s.anim = anim;
    s.lastMoveAt = now;
  }

  /** Starts or ends the world invasion on time and tells the town what changed. */
  private raidTick() {
    let inTown = 0;
    for (const s of this.sessions.values()) if (s.room === TOWN) inTown++;
    const { started, ended } = this.raid.update(this.now(), inTown);
    if (started) {
      const v = this.raid.view();
      this.broadcast(TOWN, { t: "raid_start", endsAt: v.endsAt, count: v.invaders.length });
    }
    if (ended) void this.finishRaid(ended);
    this.sendRaidIfChanged();
  }

  private sendRaidIfChanged() {
    if (!this.raid.dirty) return;
    this.raid.dirty = false;
    this.broadcast(TOWN, { t: "raid_state", ...this.raid.view() });
  }

  /** A hit on an invader. The server checks where the character stands and how hard they hit. */
  private raidHit(s: Session, invaderId: number) {
    if (s.room !== TOWN || !this.raid.active) return;
    if (!s.raidHits.hit(this.now())) return;
    const { dealt, ended } = this.raid.hit(s.id, s.level, invaderId, s.x, s.y);
    if (dealt <= 0) return;
    this.sendRaidIfChanged();
    if (ended) void this.finishRaid(ended);
  }

  /** Tells the town how it went and pays everyone who helped. */
  private async finishRaid(end: RaidEnd) {
    this.broadcast(TOWN, { t: "raid_end", won: end.won });
    this.sendRaidIfChanged();
    if (!this.raidPay) return;
    for (const p of end.payouts) {
      try {
        const paid = await this.raidPay(p.playerId, p.gold, p.gems, end.ref);
        this.sessions.get(p.playerId)?.conn.send({ t: "raid_reward", gold: p.gold, gems: p.gems, ...paid });
      } catch {
        // One failed payment must not stop the others.
      }
    }
  }

  // --- Ranked duels ---------------------------------------------------------

  /** Can stand in a duel now: in town, not in a stage, not leaving, not already in one. */
  private freeForDuel(s: Session | undefined): s is Session {
    return !!s && s.room === TOWN && !s.stage && !s.departing && !s.dueling;
  }

  /** Asks another character in town for a ranked duel. They have a few seconds to answer. */
  private duelInvite(s: Session, toId: number) {
    if (!this.duels) throw new AppError("Duels are not open", 503, "DUELS_CLOSED");
    if (toId === s.id) throw new AppError("You can't duel yourself", 422, "DUEL_SELF");
    if (!this.freeForDuel(s)) throw new AppError("You can only duel in town", 409, "DUEL_NOT_FREE");
    if (!s.duelInvites.hit(this.now())) return;
    const target = this.sessions.get(toId);
    if (!this.freeForDuel(target)) {
      s.conn.send({ t: "duel_declined", by: toId, name: this.sessions.get(toId)?.name ?? "", reason: "busy" });
      return;
    }
    const open = this.duelInvites.get(toId);
    if (open && open.expiresAt > this.now()) {
      s.conn.send({ t: "duel_declined", by: toId, name: target.name, reason: "busy" });
      return;
    }
    // One open invite per challenger: a new one replaces the old.
    for (const [to, invite] of this.duelInvites) {
      if (invite.from === s.id) {
        this.duelInvites.delete(to);
        this.sessions.get(to)?.conn.send({ t: "duel_cancel", from: s.id });
      }
    }
    const expiresAt = this.now() + this.rules.duel.inviteSeconds * 1000;
    this.duelInvites.set(toId, { from: s.id, expiresAt });
    target.conn.send({ t: "duel_invited", from: s.id, name: s.name, level: s.level, expiresAt });
    s.conn.send({ t: "duel_sent", to: toId, name: target.name, expiresAt });
  }

  /** The challenged character's answer. On a yes the server fights the duel and tells both. */
  private async duelAnswer(s: Session, fromId: number, accept: boolean) {
    const invite = this.duelInvites.get(s.id);
    if (!invite || invite.from !== fromId || invite.expiresAt <= this.now()) {
      throw new AppError("This invite is no longer open", 409, "DUEL_EXPIRED");
    }
    this.duelInvites.delete(s.id);
    const challenger = this.sessions.get(fromId);
    if (!challenger) throw new AppError("The other character left", 409, "DUEL_EXPIRED");
    if (!accept) {
      challenger.conn.send({ t: "duel_declined", by: s.id, name: s.name, reason: "declined" });
      return;
    }
    if (!this.duels || !this.freeForDuel(challenger) || !this.freeForDuel(s)) {
      challenger.conn.send({ t: "duel_declined", by: s.id, name: s.name, reason: "busy" });
      s.conn.send({ t: "duel_declined", by: fromId, name: challenger.name, reason: "busy" });
      return;
    }
    challenger.dueling = true;
    s.dueling = true;
    try {
      const duel = await this.duels(fromId, s.id);
      for (const o of [challenger, s]) if (this.sessions.get(o.id) === o) o.conn.send({ t: "duel_result", duel });
      const winner = duel.winnerId === fromId ? duel.challenger.name : duel.winnerId === s.id ? duel.opponent.name : null;
      const loser = duel.winnerId === fromId ? duel.opponent.name : duel.challenger.name;
      this.broadcast(TOWN, { t: "system", text: winner
        ? `${winner} venceu ${loser} num duelo ranqueado.`
        : `${duel.challenger.name} e ${duel.opponent.name} empataram num duelo ranqueado.` });
    } catch (err) {
      const reason = err instanceof AppError ? err.code : "SERVER_ERROR";
      challenger.conn.send({ t: "duel_declined", by: s.id, name: s.name, reason });
      s.conn.send({ t: "duel_declined", by: fromId, name: challenger.name, reason });
    } finally {
      challenger.dueling = false;
      s.dueling = false;
    }
  }

  private expireDuelInvites() {
    const now = this.now();
    for (const [to, invite] of this.duelInvites) {
      if (invite.expiresAt > now) continue;
      this.duelInvites.delete(to);
      const target = this.sessions.get(to);
      this.sessions.get(invite.from)?.conn.send({ t: "duel_declined", by: to, name: target?.name ?? "", reason: "expired" });
      target?.conn.send({ t: "duel_cancel", from: invite.from });
    }
  }

  /** A character who leaves takes their invites with them. */
  private dropDuelInvites(playerId: number) {
    for (const [to, invite] of this.duelInvites) {
      if (to === playerId) {
        this.duelInvites.delete(to);
        this.sessions.get(invite.from)?.conn.send({ t: "duel_declined", by: to, name: "", reason: "left" });
      } else if (invite.from === playerId) {
        this.duelInvites.delete(to);
        this.sessions.get(to)?.conn.send({ t: "duel_cancel", from: playerId });
      }
    }
  }

  /** Reads the guild again for a character who is online, after they joined or left one. */
  /** Shows a new outfit on a character who is online, to everyone in the same room. */
  setOutfit(playerId: number, outfit: string) {
    const s = this.sessions.get(playerId);
    if (!s) return;
    s.outfit = outfit;
    const message = { t: "outfit" as const, id: s.id, outfit };
    s.conn.send(message);
    this.broadcast(s.room, message, s.id);
  }

  refreshGuild(playerId: number) {
    const s = this.sessions.get(playerId);
    if (s) void this.loadGuild(s);
  }

  /** Looks up the character's guild once, after joining, and tells the game. */
  private async loadGuild(s: Session) {
    let guild: Session["guild"] = null;
    try {
      const found = this.guilds ? await this.guilds.membershipOf(s.id) : null;
      if (found) guild = { id: found.guildId, name: found.name };
    } catch {
      guild = null;
    }
    if (this.sessions.get(s.id) !== s) return;
    s.guild = guild;
    s.conn.send({ t: "guild", guild: guild ? { name: guild.name } : null });
  }

  /** Global chat reaches the sender's room; guild chat reaches every online member of the guild. */
  private chat(s: Session, raw: string, channel: ChatChannel = "global") {
    const text = cleanChatText(raw, this.rules.chat.maxLength);
    if (!text) return;
    if (channel === "guild" && !s.guild) {
      s.conn.send({ t: "error", code: "NO_GUILD", message: "You are not in a guild" });
      return;
    }
    if (!s.chat.hit(this.now())) {
      s.conn.send({ t: "error", code: "CHAT_TOO_FAST", message: "Wait a moment before sending more messages" });
      return;
    }
    const message: ServerMessage = { t: "chat", channel, from: s.id, name: s.name, text, at: this.now() };
    if (channel === "global") return this.broadcast(s.room, message);
    const guildId = s.guild!.id;
    for (const o of this.sessions.values()) if (o.guild?.id === guildId) o.conn.send(message);
  }

  /** Tells the town that this player is about to go through the portal. */
  private portalCountdown(s: Session, stageId: string) {
    if (s.room !== TOWN || s.stage) return;
    if (!s.portal.hit(this.now())) return;
    s.departing = true;
    this.broadcast(TOWN, { t: "portal_countdown", id: s.id, name: s.name, stageId,
      seconds: this.rules.portal.countdownSeconds }, s.id);
  }

  private portalCancel(s: Session) {
    if (!s.departing) return;
    s.departing = false;
    if (s.room === TOWN) this.broadcast(TOWN, { t: "portal_cancel", id: s.id }, s.id);
  }

  private async enterStage(s: Session, stageId: string, danger = 0) {
    if (s.stage) throw new AppError("Already in a stage", 409, "IN_STAGE");
    if (s.busy) return;
    s.busy = true;
    let loot: LootPlan | null;
    try {
      await this.stages.assertCanEnter(s.accountId, s.id, stageId, danger, true);
      loot = await this.stages.planLoot(stageId);
    } finally {
      s.busy = false;
    }
    if (!this.sessions.has(s.id) || s.stage) return;
    this.broadcast(s.room, { t: "left", id: s.id }, s.id);
    s.departing = false;
    s.room = stageRoom(stageId);
    s.stage = { id: stageId, enteredAt: this.now(), danger, loot };
    s.conn.send({ t: "stage_entered", stageId, danger, loot });
  }

  private leaveStage(s: Session) {
    if (!s.stage) return;
    this.backToTown(s);
  }

  private async stageResult(s: Session, claimedCleared: boolean, claimedKills: number) {
    const stage = s.stage;
    if (!stage) throw new AppError("Not in a stage", 409, "NOT_IN_STAGE");
    if (s.busy) return;
    // The clock and the kill count are checked here, never taken on the game's word.
    const result = settleRun(this.now() - stage.enteredAt, claimedCleared, claimedKills, this.rules);
    const { cleared, timeSeconds, score, kills } = result;
    s.busy = true;
    let gems;
    let gold;
    let experience;
    let dailyBossGems = 0;
    let events: string[] = [];
    let loot: unknown[] = [];
    let lootLost = 0;
    let items: unknown = null;
    try {
      ({ gems, gold, experience, dailyBossGems, events, loot, lootLost, items } = await this.stages.recordRun(s.accountId, s.id, stage.id, result, stage.danger, stage.loot));
    } finally {
      s.busy = false;
    }
    if (!this.sessions.has(s.id)) return;
    s.conn.send({ t: "stage_recorded", stageId: stage.id, cleared, timeSeconds, score, kills,
      gemsGained: gems.gained, gems: gems.balance,
      goldGained: gold?.gained ?? 0, gold: gold?.balance ?? null,
      experienceGained: experience.gained, level: experience.level, experience: experience.experience,
      levelsGained: experience.levelsGained, dailyBossGems, events, loot, lootLost, items });
    this.backToTown(s);
  }

  /** Pays for getting back up in the stage this session is in; the server checks the gems. */
  private async revive(s: Session) {
    const stage = s.stage;
    if (!stage) throw new AppError("Not in a stage", 409, "NOT_IN_STAGE");
    if (s.busy) return;
    s.busy = true;
    try {
      const paid = await this.stages.reviveOnline(s.accountId, s.id, stage.id, stage.enteredAt);
      if (this.sessions.has(s.id)) s.conn.send({ t: "revived", gems: paid.gems, spent: paid.spent });
    } finally {
      s.busy = false;
    }
  }

  private backToTown(s: Session) {
    const { town } = this.rules;
    s.stage = null;
    s.room = TOWN;
    s.x = town.spawnX;
    s.y = town.spawnY;
    s.anim = "idle";
    s.lastMoveAt = this.now();
    s.conn.send({ t: "stage_left", room: TOWN, x: s.x, y: s.y });
    s.conn.send({ t: "state", players: this.others(s) });
    if (this.raid.active) s.conn.send({ t: "raid_state", ...this.raid.view() });
    this.broadcast(TOWN, { t: "joined", player: view(s) }, s.id);
  }

  private remove(s: Session) {
    this.sessions.delete(s.id);
    this.dropDuelInvites(s.id);
    this.broadcast(s.room, { t: "left", id: s.id }, s.id);
  }

  private others(s: Session): PublicPlayer[] {
    const out: PublicPlayer[] = [];
    for (const o of this.sessions.values()) if (o.id !== s.id && o.room === s.room) out.push(view(o));
    return out;
  }

  private broadcast(room: string, message: ServerMessage, exceptId?: number) {
    for (const o of this.sessions.values()) {
      if (o.room === room && o.id !== exceptId) o.conn.send(message);
    }
  }
}

function view(s: Session): PublicPlayer {
  return { id: s.id, name: s.name, vocation: s.vocation, outfit: s.outfit, level: s.level, x: s.x, y: s.y, dir: s.dir, anim: s.anim };
}

declare module "fastify" {
  interface FastifyInstance {
    gameWorld: GameWorld;
  }
}
