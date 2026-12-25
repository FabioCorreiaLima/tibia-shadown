import type { FastifyInstance } from "fastify";
import websocket from "@fastify/websocket";
import type { WebSocket } from "ws";
import type { ServerMessage } from "./protocol.js";
import { WorldSocket, type Doorway } from "./world-socket.js";

const FULL: ServerMessage = { t: "error", code: "SERVER_FULL", message: "The world is full, try again soon" };

/**
 * The /ws socket. The first message must be {"t":"hello"} with the same
 * token the HTTP API hands out at login, and a character of that account.
 */
export async function realtimeRoutes(app: FastifyInstance, door: Doorway) {
  const { rules } = door.world;
  await app.register(websocket, { options: { maxPayload: rules.maxMessageBytes } });

  app.get("/online", async () => door.world.stats());

  // Counts the ones that haven't said hello yet too, so they can't pile up past the limit.
  let openSockets = 0;

  app.get("/ws", { websocket: true }, (socket: WebSocket, request) => {
    if (openSockets >= rules.maxConnections) {
      socket.on("error", () => socket.terminate());
      socket.send(JSON.stringify(FULL));
      socket.close(1013, "full");
      return;
    }
    openSockets++;
    socket.on("close", () => { openSockets--; });
    new WorldSocket(socket, app.addressOf(request), app, door);
  });
}
