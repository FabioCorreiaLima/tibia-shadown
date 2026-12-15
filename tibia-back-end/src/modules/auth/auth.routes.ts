import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import type { Session } from "./auth.types.js";
import type { AuthService } from "./auth.service.js";

const credentials = z.object({
  email: z.string().trim().email().max(254),
  password: z.string().min(6).max(128),
});

const registerBody = credentials.extend({
  name: z.string().trim().min(2).max(150),
  class_id: z.string().trim().min(1).max(50).optional(),
  vocation: z.string().trim().min(1).max(50).optional(),
});

export async function authRoutes(app: FastifyInstance, opts: { auth: AuthService; attemptsPer15Min: number }) {
  // Slows down password guessing: few tries per address, then 429 for a while.
  const limited = { config: { rateLimit: { max: opts.attemptsPer15Min, timeWindow: "15 minutes" } } };

  const issue = (session: Session) => ({
    token: app.jwt.sign({ sub: String(session.userId), accountId: session.accountId }),
    user: session,
  });

  app.post("/auth/register", limited, async (request, reply) => {
    const body = registerBody.parse(request.body);
    const session = await opts.auth.register({
      email: body.email,
      password: body.password,
      name: body.name,
      class_id: body.class_id,
      vocation: body.vocation,
    });
    return reply.status(201).send(issue(session));
  });

  app.post("/auth/login", limited, async (request) => {
    const body = credentials.parse(request.body);
    return issue(await opts.auth.login(body.email, body.password));
  });

  app.get("/auth/me", { preHandler: requireAuth }, async (request) => {
    return { user: await opts.auth.me(currentUser(request).userId) };
  });
}
