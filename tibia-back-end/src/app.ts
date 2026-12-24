import Fastify, { type FastifyInstance } from "fastify";
import cors from "@fastify/cors";
import jwt from "@fastify/jwt";
import helmet from "@fastify/helmet";
import rateLimit from "@fastify/rate-limit";
import type { Env } from "./config/env.js";
import type { Db } from "./database/pool.js";
import type { AppServices } from "./container.js";
import type { SessionClaims } from "./modules/auth/auth.service.js";
import { clientAddress } from "./shared/http/client-address.js";
import { neverStoreByDefault } from "./shared/http/cache.js";
import { errorHandler, unknownAddress } from "./shared/http/error-handler.js";
import { healthRoutes } from "./modules/health/health.routes.js";
import { authRoutes } from "./modules/auth/auth.routes.js";
import { playerRoutes } from "./modules/players/player.routes.js";
import { gameStateRoutes } from "./modules/game-state/game-state.routes.js";
import { stageRoutes } from "./modules/stages/stage.routes.js";
import { gemRoutes } from "./modules/gems/gem.routes.js";
import { dailyTaskRoutes } from "./modules/daily-tasks/daily-task.routes.js";
import { dailyCreatureRoutes } from "./modules/daily-creature/daily-creature.routes.js";
import { bankRoutes } from "./modules/bank/bank.routes.js";
import { rouletteRoutes } from "./modules/roulette/roulette.routes.js";
import { chestRoutes } from "./modules/chests/chest.routes.js";
import { wearRoutes } from "./modules/wear/wear.routes.js";
import { enchantmentRoutes } from "./modules/enchantments/enchantment.routes.js";
import { outfitRoutes } from "./modules/outfits/outfit.routes.js";
import { loyaltyRoutes } from "./modules/loyalty/loyalty.routes.js";
import { feedbackRoutes } from "./modules/feedback/feedback.routes.js";
import { guildRoutes } from "./modules/guilds/guild.routes.js";
import { forgeRoutes } from "./modules/forge/forge.routes.js";
import { staminaRoutes } from "./modules/stamina/stamina.routes.js";
import { idleTrainingRoutes } from "./modules/idle-training/idle-training.routes.js";
import { dailyBossRoutes } from "./modules/daily-boss/daily-boss.routes.js";
import { inventoryRoutes } from "./modules/inventory/inventory.routes.js";
import { playerItemsRoutes } from "./modules/inventory/player-items.routes.js";
import { itemRoutes } from "./modules/items/item.routes.js";
import { contentRoutes } from "./modules/content/content.routes.js";
import { vocationRoutes } from "./modules/vocations/vocation.routes.js";
import { worldRoutes } from "./modules/world/world.routes.js";
import { npcRoutes } from "./modules/npcs/npc.routes.js";
import { monsterRoutes } from "./modules/monsters/monster.routes.js";
import { spellRoutes } from "./modules/spells/spell.routes.js";
import { marketRoutes } from "./modules/market/market.routes.js";
import { rankingRoutes } from "./modules/ranking/ranking.routes.js";
import { duelRoutes } from "./modules/duels/duel.routes.js";
import { eventRoutes } from "./modules/events/events.routes.js";
import { townRoutes } from "./modules/town/town.routes.js";
import { TownService } from "./modules/town/town.service.js";
import { goldRoutes } from "./modules/gold/gold.routes.js";
import { createWorld } from "./realtime/create-world.js";
import { realtimeRoutes } from "./realtime/realtime.routes.js";

export interface AppDeps {
  env: Pick<Env, "CORS_ORIGIN" | "JWT_SECRET" | "NODE_ENV" | "TRUST_PROXY" | "AUTH_RATE_LIMIT">;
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
  // Every route: at most 300 requests a minute per address. Login and sign-up
  // set a much lower limit of their own to slow down password guessing.
  await app.register(rateLimit, { global: true, max: env.NODE_ENV === "test" ? 10_000 : 300, timeWindow: "1 minute",
    keyGenerator: (request) => clientAddress(request, Boolean(env.TRUST_PROXY)) });
  await app.register(jwt, { secret: env.JWT_SECRET, sign: { expiresIn: "24h", algorithm: "HS256" }, verify: { algorithms: ["HS256"] } });
  neverStoreByDefault(app);
  app.setErrorHandler(errorHandler);
  app.setNotFoundHandler(unknownAddress);
  app.decorate("checkSession", (claims: SessionClaims) => s.auth.assertSession(claims));

  await app.register(healthRoutes, { db });
  await app.register(authRoutes, {
    auth: s.auth, attemptsPer15Min: env.AUTH_RATE_LIMIT, players: s.players, vocations: s.vocations, world: s.world, resets: s.resets, remembered: s.remembered,
  });
  await app.register(playerRoutes, { players: s.players });
  await app.register(gameStateRoutes, { gameState: s.gameState });
  await app.register(stageRoutes, { stages: s.stages });
  await app.register(gemRoutes, { gems: s.gems });
  await app.register(dailyTaskRoutes, { dailyTasks: s.dailyTasks });
  await app.register(dailyCreatureRoutes, { dailyCreature: s.dailyCreature });
  await app.register(idleTrainingRoutes, { idleTraining: s.idleTraining });
  await app.register(staminaRoutes, { stamina: s.stamina });
  await app.register(forgeRoutes, { forge: s.forge });
  await app.register(bankRoutes, { bank: s.bank });
  await app.register(chestRoutes, { chests: s.chests });
  await app.register(rouletteRoutes, { roulette: s.roulette });
  await app.register(wearRoutes, { wear: s.wear });
  await app.register(enchantmentRoutes, { enchantments: s.enchantments });
  await app.register(outfitRoutes, { outfits: s.outfits });
  await app.register(loyaltyRoutes, { loyalty: s.loyalty });
  await app.register(feedbackRoutes, { feedback: s.feedback });
  await app.register(dailyBossRoutes, { dailyBoss: s.dailyBoss });
  await app.register(inventoryRoutes, { inventory: s.inventory });
  await app.register(playerItemsRoutes, { items: s.playerItems });
  await app.register(itemRoutes, { items: s.items });
  await app.register(vocationRoutes, { vocations: s.vocations });
  await app.register(worldRoutes, { world: s.world });
  await app.register(npcRoutes, { npcs: s.npcs });
  await app.register(monsterRoutes, { monsters: s.monsters });
  await app.register(spellRoutes, { spells: s.spells });
  await app.register(marketRoutes, { market: s.market });
  await app.register(rankingRoutes, { ranking: s.ranking });
  await app.register(duelRoutes, { duels: s.duels });
  await app.register(eventRoutes, { clock });
  await app.register(townRoutes, { town: new TownService(s, clock) });
  await app.register(goldRoutes, { gold: s.gold });
  await app.register(contentRoutes, { content: s.content });
  await app.register(guildRoutes, { guilds: s.guilds });

  // The online world lives in the same process, behind the same login.
  const world = createWorld(s, app.log, clock);
  app.decorate("gameWorld", world);
  await app.register(realtimeRoutes, { world, players: s.players, loyalty: s.loyalty, offline: s.idleTraining });
  app.addHook("onReady", async () => world.start());
  app.addHook("preClose", () => world.stop());
  return app;
}
