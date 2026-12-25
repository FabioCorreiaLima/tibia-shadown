import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { rowId } from "../../shared/http/fields.js";
import { cleanLine } from "../../shared/text.js";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { isInternal } from "../../shared/http/client-address.js";
import { AttemptLimiter } from "../../shared/attempt-limiter.js";
import type { AuthService } from "./auth.service.js";
import type { SignedIn } from "./session.js";
import type { SignUpService } from "./sign-up.service.js";
import type { RememberedLoginService } from "./remembered-login.service.js";
import type { PasswordResetService } from "./password-reset.service.js";
import { CHARACTER_NAME } from "../players/player.routes.js";
import { AppError } from "../../shared/errors.js";

const credentials = z.strictObject({
  email: z.string().trim().email().max(254),
  password: z.string().min(6).max(128),
});

// The sign-up screen creates the account and the first character together.
const newCharacter = z.strictObject({
  name: CHARACTER_NAME,
  // Either the vocation's id or its name (Knight, Paladin, Sorcerer, Druid).
  vocationId: rowId.optional(),
  vocation: z.string().trim().min(1).max(50).optional(),
  serverId: rowId.optional(),
}).refine((c) => c.vocationId !== undefined || c.vocation !== undefined, {
  message: "Choose a vocation", path: ["vocation"],
});

const forgotBody = z.strictObject({ email: credentials.shape.email });
const resetBody = z.strictObject({
  email: credentials.shape.email,
  code: z.string().trim().regex(/^\d{6}$/, "The code has 6 digits"),
  password: credentials.shape.password,
});

/** The token of a device that stays signed in: 32 random bytes in base64url. */
const deviceBody = z.strictObject({ token: z.string().min(20).max(100) });
/** A device is remembered as part of signing in, not later with a session that leaked. */
const REMEMBER_WITHIN_SECONDS = 5 * 60;

const registerBody = credentials.extend({
  name: z.string().overwrite((name) => cleanLine(name, 150)).min(2).optional(),
  character: newCharacter.optional(),
});

interface AuthRouteOptions {
  auth: AuthService;
  signUp: SignUpService;
  attemptsPer15Min: number;
  accountsPerAddress: number;
  resets: PasswordResetService;
  remembered: RememberedLoginService;
}

export async function authRoutes(app: FastifyInstance, opts: AuthRouteOptions) {
  // Slows down password guessing: few tries per address, then 429 for a while.
  const limited = { config: { rateLimit: { max: opts.attemptsPer15Min, timeWindow: "15 minutes" } } };

  // And per e-mail, for guesses that come from many addresses.
  const perEmail = (attempts: number) => new AttemptLimiter(attempts, 15 * 60_000);
  // Far above what one address may try, so nobody keeps a player out with a few wrong passwords.
  const logins = perEmail(100);
  const forgets = perEmail(5);
  const resets = perEmail(10);
  const keyOf = (email: string) => email.toLowerCase();

  const issue = ({ session, claims }: SignedIn) => ({ token: app.jwt.sign(claims), user: session });

  app.post("/auth/register", limited, async (request, reply) => {
    const body = registerBody.parse(request.body);
    const address = app.addressOf(request);
    // Without the player's own address everyone would share the same two accounts.
    const origin = { address, mostAccounts: isInternal(address) ? Infinity : opts.accountsPerAddress };
    const { player, ...signedIn } = await opts.signUp.signUp(body, origin);
    return reply.status(201).send({ ...issue(signedIn), ...(player && { player }) });
  });

  app.post("/auth/login", limited, async (request) => {
    const body = credentials.parse(request.body);
    logins.hit(keyOf(body.email));
    const signedIn = await opts.auth.login(body.email, body.password);
    logins.forget(keyOf(body.email));
    return issue(signedIn);
  });

  app.post("/auth/remember", { preHandler: requireAuth }, async (request, reply) => {
    if (Date.now() / 1000 - (request.user.iat ?? 0) > REMEMBER_WITHIN_SECONDS) {
      throw new AppError("Sign in again to stay signed in", 422, "LOGIN_TOO_OLD");
    }
    return reply.status(201).send({ token: await opts.remembered.remember(request.user) });
  });

  // The token can't be guessed, so the general limit of requests is enough here.
  app.post("/auth/resume", async (request) => issue(await opts.remembered.resume(deviceBody.parse(request.body).token)));

  // Whoever holds the token may give it up, even after the session ended.
  app.post("/auth/forget", async (request) => {
    await opts.remembered.forget(deviceBody.parse(request.body).token);
    return { ok: true };
  });

  // Always 202 for a valid address, whether or not it has an account.
  app.post("/auth/forgot-password", limited, async (request, reply) => {
    const body = forgotBody.parse(request.body);
    forgets.hit(keyOf(body.email));
    await opts.resets.request(body.email);
    return reply.status(202).send({ ok: true });
  });

  app.post("/auth/reset-password", limited, async (request) => {
    const body = resetBody.parse(request.body);
    resets.hit(keyOf(body.email));
    await opts.resets.reset(body.email, body.code, body.password);
    logins.forget(keyOf(body.email));
    return { ok: true };
  });

  app.get("/auth/me", { preHandler: requireAuth }, async (request) =>
    ({ user: await opts.auth.me(currentUser(request).userId) }));
}
