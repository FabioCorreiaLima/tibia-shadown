import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { GameStateService } from "./game-state.service.js";

const saveBody = z.object({ state: z.record(z.string(), z.unknown()) });

export async function gameStateRoutes(app: FastifyInstance, opts: { gameState: GameStateService }) {
  app.addHook("preHandler", requireAuth);

  // Always 200 with a body: the game's web build (Godot HTTPRequest in the
  // browser) reads an empty body as a dropped connection.
  app.get("/players/:id/state", async (request) =>
    opts.gameState.load(...ownCharacter(request)));

  app.put("/players/:id/state", async (request) => {
    const { state } = saveBody.parse(request.body);
    return opts.gameState.save(...ownCharacter(request), state);
  });
}
