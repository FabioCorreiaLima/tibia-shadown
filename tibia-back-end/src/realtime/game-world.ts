import { AppError } from "../shared/errors.js";
import { consoleLog, type Log } from "../shared/log.js";
import type { GuildService } from "../modules/guilds/guild.service.js";
import type { Player } from "../modules/players/player.types.js";
import type { StageService } from "../modules/stages/stage.service.js";
import { bracketOfLevel } from "../modules/ranking/ranking.service.js";
import { ArenaHall, type ArenaDuels } from "./arena-hall.js";
import { DuelLobby, type DuelRunner } from "./duel-lobby.js";
import type { Anim, ChatChannel, ClientMessage, Direction, PublicPlayer, ServerMessage } from "./protocol.js";
import { cleanLine } from "../shared/text.js";
import { newSession, publicView, RAID_ARENA, stageRoom, TOWN, type Connection, type Session } from "./session.js";
import { tryMove, type Ground } from "./movement.js";
import { TOWN_LAYOUT } from "./town-map.js";
import { WORLD_RULES, type WorldRules } from "./world-rules.js";
import { RaidHall, type RaidFee, type RaidPay } from "./raid-hall.js";

export interface WorldDeps {
  stages: StageService;
  guilds?: Pick<GuildService, "membershipOf">;
  raidPay?: RaidPay;
  raidFee?: RaidFee;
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
  private readonly raid: RaidHall;
  private readonly duels: DuelLobby;
  private readonly arena: ArenaHall;
  private readonly now: () => number;
  private readonly log: Log;
  /** Work started by a message or a tick and not finished yet, waited for when the server stops. */
  private readonly running = new Set<Promise<unknown>>();
  private timer: NodeJS.Timeout | null = null;
  /** The rooms where someone moved since the last tick. */
  private readonly movedIn = new Set<string>();

  constructor(private readonly deps: WorldDeps) {
    this.now = deps.now ?? Date.now;
    this.log = deps.log ?? consoleLog;
    const free = (s: Session | undefined): s is Session => !!s && s.room === TOWN && !s.away && !s.departing && !s.dueling;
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
    this.raid = new RaidHall({
      pay: deps.raidPay ?? null,
      fee: deps.raidFee ?? null,
      isHere: (s) => this.isHere(s),
      sessionOf: (id) => this.sessions.get(id),
      free,
      inRoom: (room) => this.inRoom(room),
      broadcast: (room, message) => this.broadcast(room, message),
      enter: (s, room, at) => {
        this.arena.stopLooking(s);
        this.leaveTown(s, room);
        this.place(s, at);
        s.conn.send({ t: "state", players: this.others(s) });
        this.broadcast(room, { t: "joined", player: publicView(s) }, s.id);
      },
      backToTown: (s) => this.backToTown(s),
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
  join(player: Player, conn: Connection, away = false) {
    const old = this.sessions.get(player.id);
    if (old) this.kick(old, "REPLACED", "This character connected somewhere else", 4009);
    const s = newSession(player, conn, this.rules, this.now(), away);
    this.sessions.set(s.id, s);
    conn.send({ t: "welcome", you: publicView(s), room: s.room, players: this.others(s), tickRate: this.rules.tickRate });
    this.showArrival(s);
    this.raid.greet(s);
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
        case "raid_hit": return s.away ? undefined : await this.raid.hit(s, message.id);
        case "raid_arena_enter": return await this.inOrder(s, () => this.raid.enterArena(s));
        case "raid_arena_leave": return this.raid.leaveArena(s);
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

  tick() {
    const paying = this.raid.tick();
    if (paying) this.track(paying);
    this.duels.expire();
    for (const closing of this.arena.tick()) this.track(closing);
    this.track(this.arena.pair());
    this.sendPositions(TOWN);
    this.sendPositions(RAID_ARENA);
  }

  /** Sends a room the latest positions of everyone in it, when they changed. */
  private sendPositions(room: string) {
    const here = this.inRoom(room);
    const moved = this.movedIn.delete(room);
    if (here.length < 2 || (!moved && !here.some((s) => s.missedState))) return;
    // Each character becomes text once; what each one receives only leaves themselves out.
    const views = here.filter((s) => !s.away).map((s) => ({ id: s.id, text: JSON.stringify(publicView(s)) }));
    here.forEach((s) => {
      if (!moved && !s.missedState) return;
      const players = views.filter((v) => v.id !== s.id).map((v) => v.text).join(",");
      s.missedState = !s.conn.sendText(`{"t":"state","players":[${players}]}`, true);
    });
  }

  private move(s: Session, x: number, y: number, dir: Direction, anim: Anim) {
    if (this.arena.has(s.id)) return this.arena.move(s, x, y, dir, anim);
    if (s.away || (s.room !== TOWN && s.room !== RAID_ARENA)) return;
    const now = this.now();
    if (!s.moves.hit(now)) return;
    // Walls are checked on the server too, so a changed client can't walk through them.
    if (!tryMove(s, x, y, dir, anim, now, s.room === TOWN ? this.townGround : this.raid.ground)) {
      s.conn.send({ t: "correction", x: s.x, y: s.y });
      return;
    }
    this.movedIn.add(s.room);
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

  /** A character who is online left to train or hunt offline, or came back. It still hears and sees the town. */
  setAway(playerId: number, away: boolean) {
    const s = this.sessions.get(playerId);
    if (!s || s.away === away) return;
    s.away = away;
    if (!away) return this.showArrival(s);
    this.arena.stopLooking(s);
    this.duels.drop(s.id);
    this.broadcast(s.room, { t: "left", id: s.id }, s.id);
  }

  /** Tells the room this character is there now, unless it is away. */
  private showArrival(s: Session) {
    if (!s.away) this.broadcast(s.room, { t: "joined", player: publicView(s) }, s.id);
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
    const text = cleanLine(raw, this.rules.chat.maxLength);
    if (!text) return;
    if (channel === "guild" && !s.guild) throw new AppError("You are not in a guild", 409, "NO_GUILD");
    if (!s.chat.hit(this.now())) throw new AppError("Wait a moment before sending more messages", 429, "CHAT_TOO_FAST");
    const message: ServerMessage = { t: "chat", channel, from: s.id, name: s.name, text, at: this.now() };
    if (channel === "global") return this.broadcast(s.room, message);
    const guildId = s.guild!.id;
    this.sendTo([...this.sessions.values()].filter((o) => o.guild?.id === guildId), message);
  }

  // --- Portal and stages ----------------------------------------------------

  /** Runs a stage message after the ones of the same character that came before it. */
  private inOrder(s: Session, work: () => Promise<void>): Promise<void> {
    const next = s.stageWork.then(work);
    s.stageWork = next.catch(() => undefined);
    return next;
  }

  private async enterStage(s: Session, stageId: string, danger: number) {
    // No duel can start while the run is being opened.
    s.departing = true;
    try {
      await this.openStage(s, stageId, danger);
    } finally {
      s.departing = false;
    }
  }

  private async openStage(s: Session, stageId: string, danger: number) {
    if (!this.isHere(s)) return;
    if (s.dueling) throw new AppError("You are in a duel", 409, "DUEL_NOT_FREE");
    if (s.room !== TOWN) throw new AppError("Already in a stage", 409, "IN_STAGE");
    if (!s.stageEntries.hit(this.now())) throw new AppError("Wait a moment before entering again", 429, "ENTER_TOO_FAST");
    const { runId, loot, stamina } = await this.deps.stages.enterOnline(s.accountId, s.id, stageId, danger);
    if (!this.isHere(s)) return;
    this.arena.stopLooking(s);
    this.leaveTown(s, stageRoom(stageId));
    s.stage = { id: stageId, runId, danger };
    s.conn.send({ t: "stage_entered", stageId, danger, loot, stamina });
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
    s.room = room;
  }

  private backToTown(s: Session) {
    const { spawnX, spawnY } = this.rules.town;
    if (s.room === RAID_ARENA) this.broadcast(s.room, { t: "left", id: s.id }, s.id);
    s.stage = null;
    s.room = TOWN;
    this.place(s, [spawnX, spawnY]);
    s.conn.send({ t: "stage_left", room: TOWN, x: s.x, y: s.y });
    s.conn.send({ t: "state", players: this.others(s) });
    this.raid.greet(s);
    this.showArrival(s);
  }

  /** Stands the character here, with no steps left over from where they were. */
  private place(s: Session, [x, y]: readonly [number, number]) {
    s.x = x;
    s.y = y;
    s.anim = "idle";
    s.lastMoveAt = this.now();
    s.reach = this.rules.moveSlack;
  }

  // --- Rooms ----------------------------------------------------------------

  private inRoom(room: string) {
    return [...this.sessions.values()].filter((s) => s.room === room);
  }

  private remove(s: Session) {
    this.sessions.delete(s.id);
    this.duels.drop(s.id);
    const closing = this.arena.leave(s);
    if (closing) this.track(closing);
    this.broadcast(s.room, { t: "left", id: s.id });
  }

  private others(s: Session): PublicPlayer[] {
    return [...this.sessions.values()].filter((o) => o !== s && !o.away && o.room === s.room).map(publicView);
  }

  private broadcast(room: string, message: ServerMessage, exceptId?: number) {
    this.sendTo(this.inRoom(room).filter((o) => o.id !== exceptId), message);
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
