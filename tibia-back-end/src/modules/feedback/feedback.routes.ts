import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { writtenText } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { FEEDBACK_KINDS } from "./feedback.repository.js";
import { FEEDBACK_RULES, type FeedbackService } from "./feedback.service.js";

const feedbackBody = z.strictObject({
  kind: z.enum(FEEDBACK_KINDS),
  message: writtenText(FEEDBACK_RULES.shortest, FEEDBACK_RULES.longest),
});

export async function feedbackRoutes(app: FastifyInstance, opts: { feedback: FeedbackService }) {
  app.post("/players/:id/feedback", { preHandler: requireAuth }, async (request, reply) => {
    const { kind, message } = feedbackBody.parse(request.body);
    return reply.status(201).send(await opts.feedback.send(...ownCharacter(request), kind, message));
  });
}
