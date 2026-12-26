import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { idInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { writtenText } from "../../shared/http/fields.js";
import { FRIEND_RULES, type FriendService } from "./friend.service.js";

const askBody = z.strictObject({ name: writtenText(1, 60) });
const messageBody = z.strictObject({ text: writtenText(1, FRIEND_RULES.messageLength) });

export async function friendRoutes(app: FastifyInstance, opts: { friends: FriendService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/friends", async (request) => opts.friends.list(...ownCharacter(request)));

  app.post("/players/:id/friends", async (request) =>
    opts.friends.ask(...ownCharacter(request), askBody.parse(request.body).name));

  app.post("/players/:id/friends/:friendId/accept", async (request) =>
    opts.friends.accept(...ownCharacter(request), idInAddress(request, "friendId")));

  app.delete("/players/:id/friends/:friendId", async (request) =>
    opts.friends.remove(...ownCharacter(request), idInAddress(request, "friendId")));

  app.get("/players/:id/friends/:friendId/messages", async (request) =>
    opts.friends.conversation(...ownCharacter(request), idInAddress(request, "friendId")));

  app.post("/players/:id/friends/:friendId/messages", async (request) =>
    opts.friends.write(...ownCharacter(request), idInAddress(request, "friendId"), messageBody.parse(request.body).text));
}
