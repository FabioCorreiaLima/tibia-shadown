import Fastify, { type FastifyInstance, type FastifyRequest } from "fastify";
import cors from "@fastify/cors";
import jwt from "@fastify/jwt";
import helmet from "@fastify/helmet";
import rateLimit from "@fastify/rate-limit";
import type { Env } from "./config/env.js";
import type { Db } from "./database/pool.js";
import type { AppServices } from "./container.js";
import type { SessionClaims } from "./modules/auth/session.js";
import { clientAddress } from "./shared/http/client-address.js";
import { neverStoreByDefault } from "./shared/http/cache.js";
import { errorHandler, unknownAddress } from "./shared/http/error-handler.js";
import { httpRoutes } from "./routes.js";
import { createWorld } from "./realtime/create-world.js";
import { realtimeRoutes } from "./realtime/realtime.routes.js";

export interface AppDeps {
  env: Pick<Env, "CORS_ORIGIN" | "JWT_SECRET" | "NODE_ENV" | "TRUST_PROXY" | "AUTH_RATE_LIMIT" | "ACCOUNTS_PER_ADDRESS">;
  services: AppServices;
  db?: Db;
  /** Clock for the online world; tests pass a fake one. */
  clock?: () => number;
}

/** Believes only the nearest `hops` proxies about where a request came from. */
const trustHops = (hops: number) => (_address: string, hop: number) => hop < hops;

/** Builds the HTTP app. Services come in from outside so tests can swap them. */
export async function buildApp({ env, services: s, db, clock }: AppDeps): Promise<FastifyInstance> {
  const app = Fastify({
    logger: env.NODE_ENV === "test" ? false : {
      // Never write passwords or tokens to the logs.
      redact: ["req.headers.authorization", "req.body.password"],
    },
    // Room for any request of the game; the save has a limit of its own.
    bodyLimit: 16 * 1024,
    trustProxy: typeof env.TRUST_PROXY === "number" ? trustHops(env.TRUST_PROXY) : env.TRUST_PROXY,
  });
  const origins = env.CORS_ORIGIN.split(",").map((o) => o.trim());
  await app.register(helmet, { global: true });
  // The game saves with PUT and PATCH, so the browser has to be told those
  // methods are allowed too (the plugin allows only GET, HEAD and POST by default).
  await app.register(cors, {
    origin: origins.includes("*") ? true : origins,
    methods: ["GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    // Without it the browser asks permission again before almost every request.
    maxAge: 7200,
  });
  const addressOf = (request: FastifyRequest) => clientAddress(request, Boolean(env.TRUST_PROXY));
  // Every route: at most 300 requests a minute per address. Login and sign-up
  // set a much lower limit of their own to slow down password guessing.
  await app.register(rateLimit, { global: true, max: env.NODE_ENV === "test" ? 10_000 : 300, timeWindow: "1 minute",
    keyGenerator: addressOf });
  app.decorate("addressOf", addressOf);
  // The health check comes from the host all the time and must not wake the database.
  app.addHook("onRequest", async (request) => {
    if (!request.url.startsWith("/health")) await s.bans.assertOpen(addressOf(request));
  });
  await app.register(jwt, { secret: env.JWT_SECRET, sign: { expiresIn: "24h", algorithm: "HS256" }, verify: { algorithms: ["HS256"] } });
  neverStoreByDefault(app);
  app.setErrorHandler(errorHandler);
  app.setNotFoundHandler(unknownAddress);
  app.decorate("checkSession", (claims: SessionClaims, address: string) => s.sessions.assertSession(claims, address));

  await app.register(httpRoutes, { env, db, clock, services: s });

  // The online world lives in the same process, behind the same login.
  const world = createWorld(s, app.log, clock);
  app.decorate("gameWorld", world);
  await app.register(realtimeRoutes, { world, bans: s.bans, players: s.players, loyalty: s.loyalty, offline: s.idleTraining });
  app.addHook("onReady", async () => world.start());
  app.addHook("preClose", () => world.stop());
  return app;
}
