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
import { errorHandler } from "./shared/http/error-handler.js";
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
import { goldRoutes } from "./modules/gold/gold.routes.js";
import { GameWorld } from "./realtime/game-world.js";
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
  app.decorate("checkSession", (claims: SessionClaims) => s.auth.assertSession(claims));

  await app.register(healthRoutes, { db });
  await app.register(authRoutes, {
    auth: s.auth, attemptsPer15Min: env.AUTH_RATE_LIMIT, players: s.players, vocations: s.vocations, world: s.world, resets: s.resets, remembered: s.remembered,
  });
  await app.register(playerRoutes, { players: s.players });
  await app.register(gameStateRoutes, { gameState: s.gameState });
  await app.register(stageRoutes, { stages: s.stages });
  await app.register(gemRoutes, { gems: s.gems });
  if (s.dailyTasks) await app.register(dailyTaskRoutes, { dailyTasks: s.dailyTasks });
  if (s.dailyCreature) await app.register(dailyCreatureRoutes, { dailyCreature: s.dailyCreature });
  if (s.idleTraining) await app.register(idleTrainingRoutes, { idleTraining: s.idleTraining });
  await app.register(staminaRoutes, { stamina: s.stamina });
  if (s.forge) await app.register(forgeRoutes, { forge: s.forge });
  if (s.bank) await app.register(bankRoutes, { bank: s.bank });
  if (s.chests) await app.register(chestRoutes, { chests: s.chests });
  if (s.roulette) await app.register(rouletteRoutes, { roulette: s.roulette });
  if (s.wear) await app.register(wearRoutes, { wear: s.wear });
  if (s.enchantments) await app.register(enchantmentRoutes, { enchantments: s.enchantments });
  if (s.outfits) await app.register(outfitRoutes, { outfits: s.outfits });
  if (s.loyalty) await app.register(loyaltyRoutes, { loyalty: s.loyalty });
  if (s.feedback) await app.register(feedbackRoutes, { feedback: s.feedback });
  if (s.dailyBoss) await app.register(dailyBossRoutes, { dailyBoss: s.dailyBoss });
  if (s.inventory) await app.register(inventoryRoutes, { inventory: s.inventory });
  if (s.playerItems) await app.register(playerItemsRoutes, { items: s.playerItems });
  if (s.items) await app.register(itemRoutes, { items: s.items });
  if (s.vocations) await app.register(vocationRoutes, { vocations: s.vocations });
  if (s.world) await app.register(worldRoutes, { world: s.world });
  if (s.npcs) await app.register(npcRoutes, { npcs: s.npcs });
  if (s.monsters) await app.register(monsterRoutes, { monsters: s.monsters });
  if (s.spells) await app.register(spellRoutes, { spells: s.spells });
  if (s.market) await app.register(marketRoutes, { market: s.market });
  if (s.ranking) await app.register(rankingRoutes, { ranking: s.ranking });
  if (s.duels) await app.register(duelRoutes, { duels: s.duels });
  await app.register(eventRoutes, { clock });
  if (s.gold) await app.register(goldRoutes, { gold: s.gold });
  if (s.content) await app.register(contentRoutes, { content: s.content });

  // The online world lives in the same process, behind the same login.
  // Everyone who fought a world invasion gets gold, and gems on a win, once per invasion.
  const world = new GameWorld({
    stages: s.stages,
    guilds: s.guilds,
    // A server that restarts in the middle of the event runs the invasion again: that one pays nothing.
    raidPay: (playerId, gold, gems, ref) => s.uow.run(async () => {
      if (await s.gold?.wasPaid(playerId, "raid", ref) || await s.gems.wasPaid(playerId, "raid", ref)) return null;
      return {
        goldBalance: s.gold && gold > 0 ? await s.gold.grant(playerId, gold, "raid", ref) : null,
        gemsBalance: gems > 0 ? (await s.gems.reward(playerId, gems, "raid", ref)).balance : null,
        gear: await s.wear?.spendUse(playerId),
      };
    }),
    // The boss of the invasion costs stamina, once per invasion.
    raidFee: {
      take: (who) => s.stamina.spend(who.accountId, who.id, "raidBoss"),
      giveBack: (who) => s.stamina.giveBack(who.accountId, who.id, "raidBoss"),
    },
    // A ranked duel the challenged character accepted: fought, saved and paid by the duel service.
    fightDuel: s.duels && ((a, b) => s.duels!.fight(a, b)),
    // The same duels when both fight them by hand, in the arena.
    arenaDuels: s.duels,
    now: clock,
    log: app.log,
  });
  app.decorate("gameWorld", world);
  // A new password ends every older login, here and in the online world.
  if (s.resets) s.resets.onPasswordChanged = (userId, accountId) => {
    s.auth.forget(userId);
    if (accountId !== null) world.signOut(accountId);
  };
  // A new outfit shows at once on the character, for everyone in the same room.
  if (s.outfits) s.outfits.onChange = (playerId, outfit) => world.setOutfit(playerId, outfit);
  // Who trains or hunts offline disappears from the town until they come back.
  if (s.idleTraining) s.idleTraining.onChange = (playerId, away) => world.setAway(playerId, away);
  // Experience earned in town (idle training) counts at once in the invasion and the arena.
  s.players.onLevel = (playerId, level) => world.setLevel(playerId, level);
  if (s.guildService) {
    // Joining or leaving updates the guild chat of a character who is online.
    s.guildService.onMembershipChange = (playerId) => world.refreshGuild(playerId);
    await app.register(guildRoutes, { guilds: s.guildService });
  }
  await app.register(realtimeRoutes, { world, players: s.players, loyalty: s.loyalty, offline: s.idleTraining });
  app.addHook("onReady", async () => world.start());
  app.addHook("preClose", () => world.stop());
  return app;
}
