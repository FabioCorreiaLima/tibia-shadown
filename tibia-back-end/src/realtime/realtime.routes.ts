import type { FastifyInstance } from "fastify";
import websocket from "@fastify/websocket";
import type { WebSocket } from "ws";
import type { BanService } from "../modules/bans/ban.service.js";
import type { IdleTrainingService } from "../modules/idle-training/idle-training.service.js";
import type { LoyaltyService } from "../modules/loyalty/loyalty.service.js";
import type { PlayerService } from "../modules/players/player.service.js";
import type { SessionClaims } from "../modules/auth/auth.service.js";
import { AppError } from "../shared/errors.js";
import { clientMessage, type ServerMessage } from "./protocol.js";
import { RateWindow } from "./rate-window.js";
import type { GameWorld } from "./game-world.js";
import type { Connection } from "./session.js";

/**
 * The /ws socket. The first message must be {"t":"hello"} with the same
 * token the HTTP API hands out at login, and a character of that account.
 * Until then nothing else is accepted, and after five seconds the server
 * hangs up. Oversized, binary, malformed or too frequent messages close it.
 */
export async function realtimeRoutes(app: FastifyInstance, opts: { world: GameWorld; bans: BanService; players: PlayerService; loyalty: LoyaltyService; offline: IdleTrainingService }) {
  const { world, players } = opts;
  const rules = world.rules;
  await app.register(websocket, { options: { maxPayload: rules.maxMessageBytes } });

  app.get("/online", async () => world.stats());

  // Counts the ones that haven't said hello yet too, so they can't pile up past the limit.
  let openSockets = 0;

  app.get("/ws", { websocket: true }, (socket: WebSocket, request) => {
    const address = app.addressOf(request);
    const conn: Connection = {
      send: (m: ServerMessage) => void conn.sendText(JSON.stringify(m)),
      sendText: (text, skippable = false) => {
        if (socket.readyState !== socket.OPEN) return false;
        if (socket.bufferedAmount > rules.stuckBytes) {
          socket.terminate();
          return false;
        }
        if (skippable && socket.bufferedAmount > rules.slowBytes) return false;
        socket.send(text);
        return true;
      },
      close: (code, reason) => socket.close(code, reason),
    };
    if (openSockets >= rules.maxConnections) {
      conn.send({ t: "error", code: "SERVER_FULL", message: "The world is full, try again soon" });
      socket.close(1013, "full");
      return;
    }

    openSockets++;

    let playerId: number | null = null;
    let authorizing = false;
    const flood = new RateWindow(rules.maxMessagesPerSecond, 1000);
    const helloTimer = setTimeout(() => {
      if (playerId === null) socket.close(4000, "hello timeout");
    }, rules.helloTimeoutMs);

    const refuse = (code: string, message: string, closeCode: number) => {
      conn.send({ t: "error", code, message });
      socket.close(closeCode, code.toLowerCase());
    };

    socket.on("message", async (data, isBinary) => {
      if (isBinary) return refuse("BAD_MESSAGE", "Only text messages are accepted", 1003);
      if (!flood.hit(Date.now())) return refuse("TOO_MANY_MESSAGES", "Too many messages", 4008);
      let parsed: unknown;
      try {
        parsed = JSON.parse(data.toString());
      } catch {
        return conn.send({ t: "error", code: "BAD_MESSAGE", message: "Messages must be JSON" });
      }
      const result = clientMessage.safeParse(parsed);
      if (!result.success) return conn.send({ t: "error", code: "BAD_MESSAGE", message: "Unknown or malformed message" });
      const message = result.data;

      if (playerId !== null) {
        if (!world.isConnected(playerId, conn)) return;
        await world.handle(playerId, message);
        return;
      }
      if (message.t !== "hello") return refuse("HELLO_FIRST", "Say hello with your token first", 4001);
      if (authorizing) return;
      authorizing = true;
      let claims: SessionClaims;
      try {
        claims = app.jwt.verify<SessionClaims>(message.token);
      } catch {
        return refuse("UNAUTHORIZED", "Sign in again", 4001);
      }
      try {
        await app.checkSession(claims, address);
        const player = await players.getOwned(claims.accountId, message.playerId);
        // Again, for a password changed while the character was loading.
        await app.checkSession(claims, address);
        const away = await opts.offline.isAway(player.id);
        if (socket.readyState !== socket.OPEN) return;
        clearTimeout(helloTimer);
        playerId = player.id;
        world.join(player, conn, away);
        keepChecking(claims);
      } catch (err) {
        if (!(err instanceof AppError)) {
          // Not the player's fault: the game tries again by itself after this code.
          app.log.error(err);
          return refuse("SERVER_ERROR", "Something went wrong", 1011);
        }
        return err.statusCode === 401 ? refuse(err.code, err.message, 4001) : refuse(err.statusCode === 403 ? err.code : "FORBIDDEN", err.message, 4003);
      }
      // Entering the online town counts the day for the account's loyalty.
      await opts.loyalty.markPlayed(claims.accountId).catch((err) => app.log.error(err));
    });

    let alive = true;
    socket.on("pong", () => { alive = true; });
    const keepAlive = setInterval(() => {
      if (!alive) return socket.terminate();
      alive = false;
      socket.ping();
    }, rules.pingMs);
    keepAlive.unref();

    let sessionCheck: NodeJS.Timeout | undefined;
    const keepChecking = (claims: SessionClaims) => {
      sessionCheck = setInterval(() => {
        opts.bans.assertOpen(address).then(() => app.checkSession(claims, address)).catch((err) => {
          if (err instanceof AppError) refuse(err.code, err.message, err.statusCode === 401 ? 4001 : 4003);
          else app.log.error(err);
        });
      }, rules.sessionCheckMs);
      sessionCheck.unref();
    };

    socket.on("close", () => {
      clearInterval(sessionCheck);
      openSockets--;
      clearInterval(keepAlive);
      clearTimeout(helloTimer);
      if (playerId !== null) world.leave(playerId, conn);
    });
    socket.on("error", () => socket.terminate());
  });
}
