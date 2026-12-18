import type { FastifyInstance } from "fastify";
import websocket from "@fastify/websocket";
import type { WebSocket } from "ws";
import type { LoyaltyService } from "../modules/loyalty/loyalty.service.js";
import type { PlayerService } from "../modules/players/player.service.js";
import type { AccessTokenPayload } from "../shared/http/auth.js";
import { clientMessage, type ServerMessage } from "./protocol.js";
import { RateWindow } from "./rate-window.js";
import type { Connection, GameWorld } from "./game-world.js";

/**
 * The /ws socket. The first message must be {"t":"hello"} with the same
 * token the HTTP API hands out at login, and a character of that account.
 * Until then nothing else is accepted, and after five seconds the server
 * hangs up. Oversized, binary, malformed or too frequent messages close it.
 */
export async function realtimeRoutes(app: FastifyInstance, opts: { world: GameWorld; players: PlayerService; loyalty?: LoyaltyService }) {
  const { world, players } = opts;
  const rules = world.rules;
  await app.register(websocket, { options: { maxPayload: rules.maxMessageBytes } });

  app.get("/online", async () => world.stats());

  app.get("/ws", { websocket: true }, (socket: WebSocket) => {
    const conn: Connection = {
      send: (m: ServerMessage) => {
        if (socket.readyState === socket.OPEN) socket.send(JSON.stringify(m));
      },
      close: (code, reason) => socket.close(code, reason),
    };
    if (world.connectionCount >= rules.maxConnections) {
      conn.send({ t: "error", code: "SERVER_FULL", message: "The world is full, try again soon" });
      socket.close(1013, "full");
      return;
    }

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
      let payload: AccessTokenPayload;
      try {
        payload = app.jwt.verify<AccessTokenPayload>(message.token);
      } catch {
        return refuse("UNAUTHORIZED", "Sign in again", 4001);
      }
      try {
        const player = await players.getOwned(payload.accountId, message.playerId);
        if (socket.readyState !== socket.OPEN) return;
        clearTimeout(helloTimer);
        playerId = player.id;
        world.join(player, conn);
        // Entering the online town counts the day for the account's loyalty.
        void opts.loyalty?.markPlayed(payload.accountId).catch(() => undefined);
      } catch {
        refuse("FORBIDDEN", "This character is not yours", 4003);
      }
    });

    // Hosting proxies drop quiet connections; a ping every 25 s keeps it open.
    const keepAlive = setInterval(() => {
      if (socket.readyState === socket.OPEN) socket.ping();
    }, 25_000);
    keepAlive.unref();

    socket.on("close", () => {
      clearInterval(keepAlive);
      clearTimeout(helloTimer);
      if (playerId !== null) world.leave(playerId, conn);
    });
    socket.on("error", () => socket.terminate());
  });
}
