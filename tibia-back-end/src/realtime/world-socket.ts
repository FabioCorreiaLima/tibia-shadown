import type { FastifyInstance } from "fastify";
import type { WebSocket } from "ws";
import type { SessionClaims } from "../modules/auth/session.js";
import type { BanService } from "../modules/bans/ban.service.js";
import type { IdleTrainingService } from "../modules/idle-training/idle-training.service.js";
import type { LoyaltyService } from "../modules/loyalty/loyalty.service.js";
import type { PlayerService } from "../modules/players/player.service.js";
import { AppError } from "../shared/errors.js";
import type { GameWorld } from "./game-world.js";
import { clientMessage, type ClientMessage, type ServerMessage } from "./protocol.js";
import { RateWindow } from "./rate-window.js";
import type { Connection } from "./session.js";

/** What a socket asks of the server to let a character in. */
export interface Doorway {
  world: GameWorld;
  bans: BanService;
  players: PlayerService;
  loyalty: LoyaltyService;
  offline: IdleTrainingService;
}

type Hello = Extract<ClientMessage, { t: "hello" }>;

/** Why a socket is closed, as the game reads it. */
const CLOSE = { badData: 1003, serverError: 1011, noHello: 4000, unauthorized: 4001, forbidden: 4003, flood: 4008 } as const;

/**
 * One socket of the online world, from the hello to the end. Until the hello
 * is accepted nothing else is. Oversized, binary, malformed or too frequent
 * messages close it, and so does a session that stops being valid.
 */
export class WorldSocket implements Connection {
  private readonly flood: RateWindow;
  private readonly helloTimer: NodeJS.Timeout;
  private readonly keepAlive: NodeJS.Timeout;
  private sessionCheck: NodeJS.Timeout | undefined;
  private playerId: number | null = null;
  private authorizing = false;
  private alive = true;

  constructor(
    private readonly socket: WebSocket,
    private readonly address: string,
    private readonly app: FastifyInstance,
    private readonly door: Doorway,
  ) {
    const { rules } = door.world;
    this.flood = new RateWindow(rules.maxMessagesPerSecond, 1000);
    this.helloTimer = setTimeout(() => this.close(CLOSE.noHello, "hello timeout"), rules.helloTimeoutMs);
    this.keepAlive = setInterval(() => this.ping(), rules.pingMs);
    this.keepAlive.unref();
    socket.on("message", (data, isBinary) => void this.receive(data.toString(), isBinary));
    socket.on("pong", () => { this.alive = true; });
    socket.on("close", () => this.closed());
    socket.on("error", () => socket.terminate());
  }

  // --- What the world uses ---------------------------------------------------

  send(message: ServerMessage) {
    this.sendText(JSON.stringify(message));
  }

  sendText(text: string, skippable = false): boolean {
    const { socket } = this;
    const { stuckBytes, slowBytes } = this.door.world.rules;
    if (socket.readyState !== socket.OPEN) return false;
    if (socket.bufferedAmount > stuckBytes) {
      socket.terminate();
      return false;
    }
    if (skippable && socket.bufferedAmount > slowBytes) return false;
    socket.send(text);
    return true;
  }

  close(code: number, reason: string) {
    this.socket.close(code, reason);
  }

  // --- What the game sends ---------------------------------------------------

  private async receive(text: string, isBinary: boolean) {
    if (isBinary) return this.refuse("BAD_MESSAGE", "Only text messages are accepted", CLOSE.badData);
    if (!this.flood.hit(Date.now())) return this.refuse("TOO_MANY_MESSAGES", "Too many messages", CLOSE.flood);
    const message = this.read(text);
    if (!message) return;
    const { world } = this.door;
    if (this.playerId !== null) {
      if (world.isConnected(this.playerId, this)) await world.handle(this.playerId, message);
      return;
    }
    if (message.t !== "hello") return this.refuse("HELLO_FIRST", "Say hello with your token first", CLOSE.unauthorized);
    if (this.authorizing) return;
    this.authorizing = true;
    try {
      await this.enter(message);
    } catch (err) {
      this.turnAway(err);
    }
  }

  private read(text: string): ClientMessage | null {
    let parsed: unknown;
    try {
      parsed = JSON.parse(text);
    } catch {
      this.send({ t: "error", code: "BAD_MESSAGE", message: "Messages must be JSON" });
      return null;
    }
    const result = clientMessage.safeParse(parsed);
    if (result.success) return result.data;
    this.send({ t: "error", code: "BAD_MESSAGE", message: "Unknown or malformed message" });
    return null;
  }

  // --- Getting in ------------------------------------------------------------

  private async enter({ token, playerId }: Hello) {
    const { world, players, offline, loyalty } = this.door;
    const claims = this.claimsOf(token);
    await this.app.checkSession(claims, this.address);
    const player = await players.getOwned(claims.accountId, playerId);
    // Again, for a password changed while the character was loading.
    await this.app.checkSession(claims, this.address);
    const away = await offline.isAway(player.id);
    if (this.socket.readyState !== this.socket.OPEN) return;
    clearTimeout(this.helloTimer);
    this.playerId = player.id;
    world.join(player, this, away);
    this.sessionCheck = setInterval(() => void this.recheck(claims), world.rules.sessionCheckMs);
    this.sessionCheck.unref();
    // Entering the online town counts the day for the account's loyalty.
    await loyalty.markPlayed(claims.accountId).catch((err) => this.app.log.error(err));
  }

  private claimsOf(token: string): SessionClaims {
    try {
      return this.app.jwt.verify<SessionClaims>(token);
    } catch {
      throw new AppError("Sign in again", 401, "UNAUTHORIZED");
    }
  }

  private turnAway(err: unknown) {
    if (!(err instanceof AppError)) {
      // Not the player's fault: the game tries again by itself after this code.
      this.app.log.error(err);
      return this.refuse("SERVER_ERROR", "Something went wrong", CLOSE.serverError);
    }
    if (err.statusCode === 401) return this.refuse(err.code, err.message, CLOSE.unauthorized);
    this.refuse(err.statusCode === 403 ? err.code : "FORBIDDEN", err.message, CLOSE.forbidden);
  }

  /** A ban or a new password made elsewhere ends the connection too. */
  private async recheck(claims: SessionClaims) {
    try {
      await this.door.bans.assertOpen(this.address);
      await this.app.checkSession(claims, this.address);
    } catch (err) {
      if (err instanceof AppError) this.refuse(err.code, err.message, err.statusCode === 401 ? CLOSE.unauthorized : CLOSE.forbidden);
      else this.app.log.error(err);
    }
  }

  // --- Staying and leaving ---------------------------------------------------

  private refuse(code: string, message: string, closeCode: number) {
    this.send({ t: "error", code, message });
    this.close(closeCode, code.toLowerCase());
  }

  /** Drops a socket that didn't answer the last ping. */
  private ping() {
    if (!this.alive) return this.socket.terminate();
    this.alive = false;
    this.socket.ping();
  }

  private closed() {
    clearInterval(this.sessionCheck);
    clearInterval(this.keepAlive);
    clearTimeout(this.helloTimer);
    if (this.playerId !== null) this.door.world.leave(this.playerId, this);
  }
}
