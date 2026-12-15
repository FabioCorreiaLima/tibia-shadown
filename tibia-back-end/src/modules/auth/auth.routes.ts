import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import type { Session } from "./auth.types.js";
import type { AuthService } from "./auth.service.js";
import type { PasswordResetService } from "./password-reset.service.js";
import { CHARACTER_NAME } from "../players/player.routes.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import type { VocationRepository } from "../vocations/vocation.repository.js";
import type { WorldService } from "../world/world.service.js";
import { AppError, NotFoundError } from "../../shared/errors.js";

const credentials = z.object({
  email: z.string().trim().email().max(254),
  password: z.string().min(6).max(128),
});

// The sign-up screen creates the account and the first character together.
const newCharacter = z.object({
  name: CHARACTER_NAME,
  // Either the vocation's id or its name (Knight, Paladin, Sorcerer, Druid).
  vocationId: z.number().int().positive().optional(),
  vocation: z.string().trim().min(1).max(50).optional(),
  serverId: z.number().int().positive().optional(),
}).strict().refine((c) => c.vocationId !== undefined || c.vocation !== undefined, {
  message: "Choose a vocation", path: ["vocation"],
});

const forgotBody = z.object({ email: credentials.shape.email }).strict();
const resetBody = z.object({
  email: credentials.shape.email,
  code: z.string().trim().regex(/^\d{6}$/, "The code has 6 digits"),
  password: credentials.shape.password,
}).strict();

const registerBody = credentials.extend({
  name: z.string().trim().min(2).max(150).optional(),
  character: newCharacter.optional(),
}).strict();

interface AuthRouteOptions {
  auth: AuthService;
  attemptsPer15Min: number;
  players?: PlayerService;
  vocations?: VocationRepository;
  world?: WorldService;
  resets?: PasswordResetService;
}

export async function authRoutes(app: FastifyInstance, opts: AuthRouteOptions) {
  // Slows down password guessing: few tries per address, then 429 for a while.
  const limited = { config: { rateLimit: { max: opts.attemptsPer15Min, timeWindow: "15 minutes" } } };

  const issue = (session: Session) => ({
    token: app.jwt.sign({ sub: String(session.userId), accountId: session.accountId }),
    user: session,
  });

  app.post("/auth/register", limited, async (request, reply) => {
    const body = registerBody.parse(request.body);
    const name = body.name ?? body.character?.name ?? body.email.split("@")[0]!;
    if (!body.character) {
      return reply.status(201).send(issue(await opts.auth.register({ email: body.email, password: body.password, name })));
    }
    if (!opts.players) throw new AppError("Characters are not available here", 501, "NOT_AVAILABLE");
    const players = opts.players;
    const character = {
      name: body.character.name,
      vocationId: await resolveVocation(body.character),
      serverId: await resolveServer(body.character.serverId),
    };
    // Name and vocation are checked before the account exists, so a taken
    // name doesn't leave an account with no character behind.
    await players.checkNew(character);
    const { session, extra: playerId } = await opts.auth.registerWith(
      { email: body.email, password: body.password, name },
      (accountId, tx) => players.insert(accountId, character, tx),
    );
    const player: Player = await players.loadCreated(playerId!);
    return reply.status(201).send({ ...issue(session), player });
  });

  async function resolveVocation(c: { vocationId?: number; vocation?: string }): Promise<number> {
    if (c.vocationId !== undefined) return c.vocationId;
    const wanted = c.vocation!.toLowerCase();
    const found = (await opts.vocations?.list())?.find((v) => v.name.toLowerCase() === wanted);
    if (!found) throw new NotFoundError("Vocation");
    return found.id;
  }

  async function resolveServer(serverId?: number): Promise<number | null> {
    if (serverId === undefined) return null;
    const servers = (await opts.world?.servers()) ?? [];
    if (!servers.some((s) => s.id === serverId)) throw new NotFoundError("World");
    return serverId;
  }

  app.post("/auth/login", limited, async (request) => {
    const body = credentials.parse(request.body);
    return issue(await opts.auth.login(body.email, body.password));
  });

  // Always 202 for a valid address, whether or not it has an account.
  app.post("/auth/forgot-password", limited, async (request, reply) => {
    if (!opts.resets) throw new AppError("Password reset is not available here", 501, "NOT_AVAILABLE");
    const body = forgotBody.parse(request.body);
    await opts.resets.request(body.email);
    return reply.status(202).send({ ok: true });
  });

  app.post("/auth/reset-password", limited, async (request) => {
    if (!opts.resets) throw new AppError("Password reset is not available here", 501, "NOT_AVAILABLE");
    const body = resetBody.parse(request.body);
    await opts.resets.reset(body.email, body.code, body.password);
    return { ok: true };
  });

  app.get("/auth/me", { preHandler: requireAuth }, async (request) => {
    return { user: await opts.auth.me(currentUser(request).userId) };
  });
}
