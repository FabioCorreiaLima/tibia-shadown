import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { SKILLS } from "./skill-rules.js";
import type { SkillService } from "./skill.service.js";

const trainBody = z.strictObject({ skill: z.enum(SKILLS) });

export async function skillRoutes(app: FastifyInstance, opts: { skills: SkillService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/skills", async (request) => opts.skills.status(...ownCharacter(request)));

  app.post("/players/:id/skills/train", async (request) =>
    opts.skills.train(...ownCharacter(request), trainBody.parse(request.body).skill));
}
