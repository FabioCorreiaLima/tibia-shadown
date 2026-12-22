import { AppError } from "../shared/errors.js";
import { consoleLog, type Log } from "../shared/log.js";
import type { GuildRepository } from "../modules/guilds/guild.repository.js";
import type { Player } from "../modules/players/player.types.js";
import type { StageService } from "../modules/stages/stage.service.js";
import { bracketOfLevel } from "../modules/ranking/ranking.service.js";
import { ArenaHall, type ArenaDuels } from "./arena-hall.js";
import { DuelLobby, type DuelRunner } from "./duel-lobby.js";
import type { Anim, ChatChannel, ClientMessage, Direction, PublicPlayer, ServerMessage } from "./protocol.js";
import { cleanChatText } from "./rate-window.js";
import { newSession, publicView, stageRoom, TOWN, type Connection, type Session } from "./session.js";
import { tryMove, type Ground } from "./movement.js";
import { TOWN_LAYOUT } from "./town-map.js";
import { WORLD_RULES, type WorldRules } from "./world-rules.js";
import { WorldRaid, type RaidEnd } from "./world-raid.js";

/** Pays one helper of a finished invasion and wears down their gear; `ref` keeps it to once per invasion, null when it was already paid. */
export type RaidPay = (playerId: number, gold: number, gems: number, ref: string) =>
  Promise<{ goldBalance: number | null; gemsBalance: number | null; gear?: unknown } | null>;

export interface WorldDeps {
  stages: StageService;
  guilds?: GuildRepository;
  raidPay?: RaidPay;
  fightDuel?: DuelRunner;
  arenaDuels?: ArenaDuels;
  now?: () => number;
  log?: Log;
}

/**
 * The shared online world. The server owns every position: the game says
 * where it wants to go, and the world accepts it only when it is reachable
 * at walking or dashing speed inside the map. Knows nothing about sockets, so
 * it can be tested alone.
 */
export class GameWorld {
  readonly rules: WorldRules = WORLD_RULES;
  private readonly townGround: Ground = {
    width: this.rules.town.width, height: this.rules.town.height, walls: TOWN_LAYOUT.walls,
    maxSpeed: this.rules.maxSpeed, moveSlack: this.rules.moveSlack,
  };
  private readonly sessions = new Map<number, Session>();
  private readonly raid = new WorldRaid();
  private readonly duels: DuelLobby;
  private readonly arena: ArenaHall;
  private readonly now: () => number;
  private readonly log: Log;
  /** Work started by a message or a tick and not finished yet, waited for when the server stops. */
  private readonly running = new Set<Promise<unknown>>();
  private timer: NodeJS.Timeout | null = null;
  /** True when someone in town moved since the last tick. */
  private townMoved = false;

  constructor(private readonly deps: WorldDeps) {
    this.now = deps.now ?? Date.now;
    this.log = deps.log ?? consoleLog;
    const free = (s: Session | undefined): s is Session => !!s && s.room === TOWN && !s.departing && !s.dueling;
    const announce = (text: string) => this.broadcast(TOWN, { t: "system", text });
    this.arena = new ArenaHall({
      duels: deps.arenaDuels ?? null,
      isHere: (s) => this.isHere(s),
      free,
      enter: (s, room) => this.leaveTown(s, room),
      backToTown: (s) => this.backToTown(s),
      announce,
      bracketOf: (level) => bracketOfLevel(level).key,
      now: this.now,
      log: this.log,
    });
    this.duels = new DuelLobby({
      sessionOf: (id) => this.sessions.get(id),
      announce,
      free,
      arena: (a, b) => this.arena.begin(a, b),
      fight: deps.fightDuel ?? null,
      inviteSeconds: this.rules.duel.inviteSeconds,
      now: this.now,
      log: this.log,
    });
  }

  start() {
    if (this.timer) return;
    this.timer = setInterval(() => this.tick(), 1000 / this.rules.tickRate);
    this.timer.unref();
  }

  /** Closes every connection and waits for what was being saved. */
  async stop() {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
    for (const s of this.sessions.values()) s.conn.close(1001, "server stopping");
    this.sessions.clear();
    await Promise.allSettled(this.running);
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
    if (old) this.kick(old, "REPLACED", "This character connected somewhere else", 4009);
    const s = newSession(player, conn, this.rules, this.now());
    this.sessions.set(s.id, s);
    conn.send({ t: "welcome", you: publicView(s), room: s.room, players: this.others(s), tickRate: this.rules.tickRate });
    this.broadcast(s.room, { t: "joined", player: publicView(s) }, s.id);
    if (this.raid.active) conn.send({ t: "raid_state", ...this.raid.view() });
    this.track(this.loadGuild(s));
  }

  /** Called when the socket closes. Ignores a socket that was already replaced. */
  leave(playerId: number, conn: Connection) {
    const s = this.sessions.get(playerId);
    if (s && s.conn === conn) this.remove(s);
  }

  /** Ends the connections of an account whose password changed. */
  signOut(accountId: number) {
    for (const s of [...this.sessions.values()]) {
      if (s.accountId === accountId) this.kick(s, "UNAUTHORIZED", "Sign in again", 4001);
    }
  }

  private kick(s: Session, code: string, message: string, closeCode: number) {
    this.remove(s);
    s.conn.send({ t: "error", code, message });
    s.conn.close(closeCode, code.toLowerCase());
  }

  handle(playerId: number, message: ClientMessage): Promise<void> {
    const s = this.sessions.get(playerId);
    return s ? this.track(this.answer(s, message)) : Promise.resolve();
  }

  private async answer(s: Session, message: ClientMessage): Promise<void> {
    try {
      switch (message.t) {
        case "move": return this.move(s, message.x, message.y, message.dir, message.anim);
        case "chat": return this.chat(s, message.text, message.channel);
        case "enter_stage": return await this.inOrder(s, () => this.enterStage(s, message.stageId, message.danger));
        case "leave_stage": return await this.inOrder(s, () => this.leaveStage(s));
        case "stage_result": return await this.inOrder(s, () => this.stageResult(s, message.cleared, message.kills));
        case "revive": return await this.inOrder(s, () => this.revive(s));
        case "portal_countdown": return this.portalCountdown(s, message.stageId);
        case "portal_cancel": return this.portalCancel(s);
        case "raid_hit": return this.raidHit(s, message.id);
        case "duel_invite": return this.duels.invite(s, message.to, message.arena);
        case "duel_answer": return await this.duels.answer(s, message.from, message.accept);
        case "arena_look": return message.on ? await this.arena.look(s) : this.arena.stopLooking(s);
        case "arena_cast": return await this.arena.cast(s, message.spell);
        case "arena_leave": return await this.arena.leave(s);
        case "ping": return s.conn.send({ t: "pong", at: message.at, serverTime: this.now() });
        case "hello": return s.conn.send({ t: "error", code: "ALREADY_IN", message: "Already connected" });
      }
    } catch (err) {
      const known = err instanceof AppError ? err : null;
      if (!known) this.log.error({ err, playerId: s.id }, `message ${message.t} failed`);
      s.conn.send({ t: "error", code: known?.code ?? "SERVER_ERROR", message: known?.message ?? "Something went wrong" });
    }
  }

  private track<T>(work: Promise<T>): Promise<T> {
    this.running.add(work);
    const done = () => this.running.delete(work);
    work.then(done, done);
    return work;
  }

  /** False once this session left or was replaced, for work that waited on the database. */
  private isHere(s: Session) {
    return this.sessions.get(s.id) === s;
  }

  // --- Moving around --------------------------------------------------------

  /** Sends the town the latest positions of everyone in it, when they changed. */
  tick() {
    this.raidTick();
    this.duels.expire();
    for (const closing of this.arena.tick()) this.track(closing);
    this.track(this.arena.pair());
    const town = [...this.sessions.values()].filter((s) => s.room === TOWN);
    const moved = this.townMoved;
    this.townMoved = false;
    if (town.length < 2 || (!moved && !town.some((s) => s.missedState))) return;
    // Each character becomes text once; what each one receives only leaves themselves out.
    const views = town.map((s) => JSON.stringify(publicView(s)));
    town.forEach((s, i) => {
      if (!moved && !s.missedState) return;
      const players = views.filter((_, j) => j !== i).join(",");
      s.missedState = !s.conn.sendText(`{"t":"state","players":[${players}]}`, true);
    });
  }

  private move(s: Session, x: number, y: number, dir: Direction, anim: Anim) {
    if (this.arena.has(s.id)) return this.arena.move(s, x, y, dir, anim);
    if (s.room !== TOWN) return;
    const now = this.now();
    if (!s.moves.hit(now)) return;
    // Walls are checked on the server too, so a changed client can't walk through them.
    if (!tryMove(s, x, y, dir, anim, now, this.townGround)) {
      s.conn.send({ t: "correction", x: s.x, y: s.y });
      return;
    }
    this.townMoved = true;
  }

  /** Shows a new outfit on a character who is online, to everyone in the same room. */
  setOutfit(playerId: number, outfit: string) {
    const s = this.sessions.get(playerId);
    if (!s) return;
    s.outfit = outfit;
    this.broadcast(s.room, { t: "outfit", id: s.id, outfit });
  }

  /** A character who is online reached another level. */
  setLevel(playerId: number, level: number) {
    const s = this.sessions.get(playerId);
    if (s) s.level = level;
  }

  // --- World invasion -------------------------------------------------------

  /** Starts or ends the world invasion on time and tells the town what changed. */
  private raidTick() {
    let inTown = 0;
    for (const s of this.sessions.values()) if (s.room === TOWN) inTown++;
    const { started, ended } = this.raid.update(this.now(), inTown);
    if (started) {
      const v = this.raid.view();
      this.broadcast(TOWN, { t: "raid_start", endsAt: v.endsAt, count: v.invaders.length });
    }
    if (ended) this.track(this.finishRaid(ended));
    this.sendRaidIfChanged();
  }

  private sendRaidIfChanged() {
    if (!this.raid.dirty) return;
    this.raid.dirty = false;
    this.broadcast(TOWN, { t: "raid_state", ...this.raid.view() });
  }

  /**
   * A hit on an invader. The server checks where the character stands and how
   * hard they hit; the next tick tells the town.
   */
  private raidHit(s: Session, invaderId: number) {
    if (s.room !== TOWN || !this.raid.active) return;
    if (!s.raidHits.hit(this.now())) return;
    const { ended } = this.raid.hit(s.id, s.level, invaderId, s.x, s.y);
    if (ended) this.track(this.finishRaid(ended));
  }

  /** Tells the town how it went and pays everyone who helped. */
  private async finishRaid(end: RaidEnd) {
    this.broadcast(TOWN, { t: "raid_end", won: end.won });
    this.sendRaidIfChanged();
    if (!this.deps.raidPay) return;
    for (const p of end.payouts) {
      try {
        const paid = await this.deps.raidPay(p.playerId, p.gold, p.gems, end.ref);
        if (!paid) continue;
        this.sessions.get(p.playerId)?.conn.send({ t: "raid_reward", gold: p.gold, gems: p.gems, ...paid });
      } catch (err) {
        // One failed payment must not stop the others.
        this.log.error({ err, playerId: p.playerId, ref: end.ref }, "raid reward not paid");
      }
    }
  }

  // --- Chat and guild -------------------------------------------------------

  /** Reads the guild again for a character who is online, after they joined or left one. */
  refreshGuild(playerId: number) {
    const s = this.sessions.get(playerId);
    if (s) this.track(this.loadGuild(s));
  }

  /** Looks up the character's guild and tells the game. */
  private async loadGuild(s: Session) {
    let guild: Session["guild"] = null;
    try {
      const found = await this.deps.guilds?.membershipOf(s.id);
      if (found) guild = { id: found.guildId, name: found.name };
    } catch (err) {
      this.log.error({ err, playerId: s.id }, "guild not loaded");
    }
    if (!this.isHere(s)) return;
    s.guild = guild;
    s.conn.send({ t: "guild", guild: guild ? { name: guild.name } : null });
  }

  /** Global chat reaches the sender's room; guild chat reaches every online member of the guild. */
  private chat(s: Session, raw: string, channel: ChatChannel) {
    const text = cleanChatText(raw, this.rules.chat.maxLength);
    if (!text) return;
    if (channel === "guild" && !s.guild) throw new AppError("You are not in a guild", 409, "NO_GUILD");
    if (!s.chat.hit(this.now())) throw new AppError("Wait a moment before sending more messages", 429, "CHAT_TOO_FAST");
    const message: ServerMessage = { t: "chat", channel, from: s.id, name: s.name, text, at: this.now() };
    if (channel === "global") return this.broadcast(s.room, message);
    const guildId = s.guild!.id;
    this.sendTo([...this.sessions.values()].filter((o) => o.guild?.id === guildId), message);
  }

  // --- Portal and stages ----------------------------------------------------

  /** Tells the town that this player is about to go through the portal. */
  private portalCountdown(s: Session, stageId: string) {
    if (s.room !== TOWN || !s.portal.hit(this.now())) return;
    s.departing = true;
    this.broadcast(TOWN, { t: "portal_countdown", id: s.id, name: s.name, stageId,
      seconds: this.rules.portal.countdownSeconds }, s.id);
  }

  private portalCancel(s: Session) {
    if (!s.departing) return;
    s.departing = false;
    if (s.room === TOWN) this.broadcast(TOWN, { t: "portal_cancel", id: s.id }, s.id);
  }

  /** Runs a stage message after the ones of the same character that came before it. */
  private inOrder(s: Session, work: () => Promise<void>): Promise<void> {
    const next = s.stageWork.then(work);
    s.stageWork = next.catch(() => undefined);
    return next;
  }

  private async enterStage(s: Session, stageId: string, danger: number) {
    try {
      await this.openStage(s, stageId, danger);
    } catch (err) {
      // Refused: they are staying in town, free again for a duel.
      this.portalCancel(s);
      throw err;
    }
  }

  private async openStage(s: Session, stageId: string, danger: number) {
    if (!this.isHere(s)) return;
    if (s.dueling) throw new AppError("You are in a duel", 409, "DUEL_NOT_FREE");
    if (s.stage) throw new AppError("Already in a stage", 409, "IN_STAGE");
    if (!s.stageEntries.hit(this.now())) throw new AppError("Wait a moment before entering again", 429, "ENTER_TOO_FAST");
    const { runId, loot } = await this.deps.stages.enterOnline(s.accountId, s.id, stageId, danger);
    if (!this.isHere(s)) return;
    this.arena.stopLooking(s);
    this.leaveTown(s, stageRoom(stageId));
    s.stage = { id: stageId, runId, danger };
    s.conn.send({ t: "stage_entered", stageId, danger, loot });
  }

  private async leaveStage(s: Session) {
    // Whoever disconnected keeps the run, to end it over HTTP.
    if (!s.stage || !this.isHere(s)) return;
    const { runId } = s.stage;
    this.backToTown(s);
    await this.deps.stages.leaveRun(s.id, runId);
  }

  /** The clock and the kill count are checked by the stage service, never taken on the game's word. */
  private async stageResult(s: Session, claimedCleared: boolean, claimedKills: number) {
    const stage = s.stage;
    if (!stage) throw new AppError("Not in a stage", 409, "NOT_IN_STAGE");
    let done;
    try {
      done = await this.deps.stages.finishRun(s.accountId, s.id, stage.id, stage.runId, claimedCleared, claimedKills);
    } catch (err) {
      // Nothing left to finish there (it took too long, or ended elsewhere): don't leave them stuck in the stage.
      if (err instanceof AppError && err.code === "RUN_NOT_OPEN" && this.isHere(s)) this.backToTown(s);
      throw err;
    }
    if (!this.isHere(s)) return;
    const { result, gems, gold, experience, dailyBossGems, events, loot, lootLost, items, gear } = done;
    s.level = experience.level;
    s.conn.send({
      t: "stage_recorded", stageId: stage.id, cleared: result.cleared, timeSeconds: result.timeSeconds, score: result.score, kills: result.kills,
      gemsGained: gems.gained, gems: gems.balance, goldGained: gold.gained, gold: gold.balance,
      experienceGained: experience.gained, level: experience.level, experience: experience.experience, levelsGained: experience.levelsGained,
      dailyBossGems, events, loot, lootLost, items, gear,
    });
    this.backToTown(s);
  }

  /** Pays for getting back up in the stage this session is in; the server checks the gems. */
  private async revive(s: Session) {
    if (!s.stage) throw new AppError("Not in a stage", 409, "NOT_IN_STAGE");
    const { gems, spent } = await this.deps.stages.revive(s.accountId, s.id, s.stage.id, s.stage.runId);
    s.conn.send({ t: "revived", gems, spent });
  }

  private leaveTown(s: Session, room: string) {
    this.broadcast(s.room, { t: "left", id: s.id }, s.id);
    s.departing = false;
    s.room = room;
  }

  private backToTown(s: Session) {
    const { town, moveSlack } = this.rules;
    s.stage = null;
    s.room = TOWN;
    s.x = town.spawnX;
    s.y = town.spawnY;
    s.anim = "idle";
    s.lastMoveAt = this.now();
    s.reach = moveSlack;
    s.conn.send({ t: "stage_left", room: TOWN, x: s.x, y: s.y });
    s.conn.send({ t: "state", players: this.others(s) });
    if (this.raid.active) s.conn.send({ t: "raid_state", ...this.raid.view() });
    this.broadcast(TOWN, { t: "joined", player: publicView(s) }, s.id);
  }

  // --- Rooms ----------------------------------------------------------------

  private remove(s: Session) {
    this.sessions.delete(s.id);
    this.duels.drop(s.id);
    const closing = this.arena.leave(s);
    if (closing) this.track(closing);
    this.broadcast(s.room, { t: "left", id: s.id });
  }

  private others(s: Session): PublicPlayer[] {
    return [...this.sessions.values()].filter((o) => o !== s && o.room === s.room).map(publicView);
  }

  private broadcast(room: string, message: ServerMessage, exceptId?: number) {
    this.sendTo([...this.sessions.values()].filter((o) => o.room === room && o.id !== exceptId), message);
  }

  private sendTo(sessions: Session[], message: ServerMessage) {
    if (sessions.length === 0) return;
    const text = JSON.stringify(message);
    for (const s of sessions) s.conn.sendText(text);
  }
}

declare module "fastify" {
  interface FastifyInstance {
    gameWorld: GameWorld;
  }
}
