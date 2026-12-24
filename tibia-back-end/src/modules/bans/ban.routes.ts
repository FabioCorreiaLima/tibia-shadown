import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import { currentUser, idInAddress, requireAuth } from "../../shared/http/auth.js";
import { writtenText } from "../../shared/http/fields.js";
import { tidyName } from "../../shared/text.js";
import { BAN_RULES, type BanAuthor, type BanService } from "./ban.service.js";

const banBody = z.strictObject({
  character: z.string().overwrite(tidyName).min(1).max(60),
  days: z.number().int().min(1).max(BAN_RULES.longestDays),
  reason: writtenText(3, 200),
  closeAddress: z.boolean().default(false),
});

/** The GM's side of the bans; the service refuses everyone else. */
export async function banRoutes(app: FastifyInstance, opts: { bans: BanService }) {
  const author = (request: FastifyRequest): BanAuthor => ({ userId: currentUser(request).userId, address: app.addressOf(request) });

  app.get("/gm/bans", { preHandler: requireAuth }, async (request) => ({ items: await opts.bans.list(author(request)) }));

  app.post("/gm/bans", { preHandler: requireAuth }, async (request, reply) => {
    const { character, ...order } = banBody.parse(request.body);
    return reply.status(201).send(await opts.bans.ban(author(request), { characterName: character, ...order }));
  });

  app.delete("/gm/bans/:userId", { preHandler: requireAuth }, async (request) => {
    await opts.bans.lift(author(request), idInAddress(request, "userId"));
    return { ok: true };
  });
}
