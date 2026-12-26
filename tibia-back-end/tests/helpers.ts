import { InMemoryRememberedLoginRepository } from "../src/modules/auth/remembered-login.memory-repository.js";
import { buildApp } from "../src/app.js";
import { InMemoryGoldRepository } from "../src/modules/gold/gold.memory-repository.js";
import { InMemoryPlayerItemsRepository } from "../src/modules/inventory/player-items.memory-repository.js";
import { InMemoryLootTableRepository } from "../src/modules/inventory/loot-table.memory-repository.js";
import { createServices } from "../src/container.js";
import { silentLog } from "../src/shared/log.js";
import { MemoryUnitOfWork, type Snapshottable } from "../src/database/unit-of-work.js";
import { InMemoryUserRepository } from "../src/modules/auth/user.memory-repository.js";
import { InMemoryGameStateRepository } from "../src/modules/game-state/game-state.memory-repository.js";
import { InMemoryPlayerRepository } from "../src/modules/players/player.memory-repository.js";
import { InMemoryStageRepository } from "../src/modules/stages/stage.memory-repository.js";
import { InMemoryGemRepository } from "../src/modules/gems/gem.memory-repository.js";
import { InMemoryDailyTaskRepository } from "../src/modules/daily-tasks/daily-task.memory-repository.js";
import { InMemoryDailyCreatureRepository } from "../src/modules/daily-creature/daily-creature.memory-repository.js";
import { InMemoryWearRepository } from "../src/modules/wear/wear.memory-repository.js";
import { InMemoryEnchantmentRepository } from "../src/modules/enchantments/enchantment.memory-repository.js";
import { InMemoryOutfitRepository } from "../src/modules/outfits/outfit.memory-repository.js";
import { InMemoryFeedbackRepository } from "../src/modules/feedback/feedback.memory-repository.js";
import { InMemoryLoyaltyRepository } from "../src/modules/loyalty/loyalty.memory-repository.js";
import { InMemoryBankRepository } from "../src/modules/bank/bank.memory-repository.js";
import { InMemoryDustRepository } from "../src/modules/forge/dust.memory-repository.js";
import { InMemoryForgeRepository } from "../src/modules/forge/forge.memory-repository.js";
import { InMemoryMarketRepository } from "../src/modules/market/market.memory-repository.js";
import { InMemoryRankingRepository } from "../src/modules/ranking/ranking.memory-repository.js";
import { InMemoryDuelRepository } from "../src/modules/duels/duel.memory-repository.js";
import { InMemoryIdleTrainingRepository } from "../src/modules/idle-training/idle-training.memory-repository.js";
import { InMemoryStaminaRepository } from "../src/modules/stamina/stamina.memory-repository.js";
import { InMemoryBestiaryRepository } from "../src/modules/bestiary/bestiary.memory-repository.js";
import { InMemoryVipRepository } from "../src/modules/vip/vip.memory-repository.js";
import { InMemoryGemOfferRepository } from "../src/modules/gem-exchange/gem-offer.memory-repository.js";
import { InMemorySkillRepository } from "../src/modules/skills/skill.memory-repository.js";
import { InMemoryLootFilterRepository } from "../src/modules/loot-filter/loot-filter.memory-repository.js";
import { InMemoryGemOrderRepository } from "../src/modules/gem-shop/gem-order.memory-repository.js";
import { FakePayments } from "./fake-payments.js";
import { InMemoryQuestRepository } from "../src/modules/quests/quest.memory-repository.js";
import { InMemoryFriendRepository } from "../src/modules/friends/friend.memory-repository.js";
import { DjangoPasswordHasher } from "../src/shared/security/django-password.js";
import { InMemoryPasswordResetRepository } from "../src/modules/auth/password-reset.memory-repository.js";
import { MemoryMailer } from "../src/shared/mail/mailer.js";
import type { Mailer } from "../src/shared/mail/mailer.js";
import { InMemoryBanRepository } from "../src/modules/bans/ban.memory-repository.js";
import type { VocationRepository } from "../src/modules/vocations/vocation.repository.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { InMemoryGuildRepository } from "../src/modules/guilds/guild.memory-repository.js";
import type { Quest } from "../src/modules/quests/quest.repository.js";
import type { WorldRepository } from "../src/modules/world/world.repository.js";

/** Two chapters: one asks for monsters, the other for a win. */
const TEST_STORY: Quest[] = [
  { key: "first", title: "Ossos", description: "", requiredLevel: 1, kind: "kills", target: "skeleton", targetName: "Esqueleto", amount: 50,
    gold: 100, experience: 20, training: 15, items: [{ id: "potion_health", qty: 2 }] },
  { key: "second", title: "Raízes", description: "", requiredLevel: 1, kind: "clear", target: "dark_forest", targetName: "Floresta Sombria", amount: 1,
    gold: 200, experience: 40, training: 20, items: [] },
];

/** Builds the real app on top of in-memory repositories. */
export async function buildTestApp(options: { authRateLimit?: number; accountsPerAddress?: number; trustProxy?: boolean; clock?: () => number; mailer?: Mailer; content?: InMemoryContentRepository; dailyBoss?: boolean; forgeRoll?: () => number; chestRoll?: (max: number) => number; rouletteRoll?: (max: number) => number; lootRoll?: (max: number) => number; duelRoll?: (max: number) => number; stageFamily?: string; startLevel?: number } = {}) {
  // Every change that takes more than one step undoes them all on failure, as one database transaction would.
  const stores: Snapshottable[] = [];
  const uow = new MemoryUnitOfWork(stores);
  const users = new InMemoryUserRepository();
  const playerRepo = new InMemoryPlayerRepository(new Map([[1, "Knight"], [2, "Sorcerer"], [3, "Paladin"], [4, "Druid"]]));
  playerRepo.startLevel = options.startLevel ?? playerRepo.startLevel;
  const stageRepo = new InMemoryStageRepository([
    { id: "dark_forest", title: "Floresta Sombria", description: "", levelRequired: 1, sortOrder: 1, available: true },
    { id: "poison_swamp", title: "Pântano Venenoso", description: "", levelRequired: 35, sortOrder: 2, available: true },
  ]);
  const vocations: VocationRepository = {
    list: async () => [
      { id: 1, name: "Knight", description: "" },
      { id: 2, name: "Sorcerer", description: "" },
      { id: 3, name: "Paladin", description: "" },
      { id: 4, name: "Druid", description: "" },
    ],
  };
  // Few iterations so tests stay fast; the format is the same.
  const hasher = new DjangoPasswordHasher(1_000);
  const mailer = options.mailer ?? new MemoryMailer();
  const resetCodes = new InMemoryPasswordResetRepository();
  const accountOf = (id: number) => playerRepo.players.find((p) => p.id === id)?.accountId ?? -id;
  const gemRepo = new InMemoryGemRepository(accountOf);
  const vipRepo = new InMemoryVipRepository(accountOf);
  const gemOrderRepo = new InMemoryGemOrderRepository();
  const payments = new FakePayments();
  const gemOfferRepo = new InMemoryGemOfferRepository((id) => playerRepo.players.find((p) => p.id === id)?.name ?? `#${id}`);
  const bestiaryRepo = new InMemoryBestiaryRepository([{ key: "skeleton", name: "Esqueleto", level: 1 }],
    (id, key) => goldRepo.count(id, "bestiary", `${key}:`));
  const dailyTaskRepo = new InMemoryDailyTaskRepository();
  const staminaRepo = new InMemoryStaminaRepository();
  const trainingRepo = new InMemoryIdleTrainingRepository();
  const guildRepo = new InMemoryGuildRepository();
  const content = options.content ?? new InMemoryContentRepository();
  const goldRepo = new InMemoryGoldRepository(options.clock);
  const itemsRepo = new InMemoryPlayerItemsRepository();
  const dustRepo = new InMemoryDustRepository();
  const bankRepo = new InMemoryBankRepository(options.clock);
  const forgeRepo = new InMemoryForgeRepository();
  const enchantmentRepo = new InMemoryEnchantmentRepository();
  const marketRepo = new InMemoryMarketRepository(async (id) => (await playerRepo.findById(id))?.name ?? `#${id}`, options.clock);
  // Every item in every list: the level of the stage alone decides what falls.
  const anyItem = (await content.items()).filter(([, i]) => !["material", "backpack", "key"].includes(i.type))
    .map(([id]) => ({ id, weight: 1, min: 1, max: 1 }));
  const lootTables = new InMemoryLootTableRepository([
    { key: "skeleton", name: "Esqueleto", family: options.stageFamily ?? "", boss: false, quantity: 1, items: anyItem },
    { key: "thorn_matriarch", name: "Matriarca dos Espinhos", family: "boss", boss: true, quantity: 1, items: anyItem },
  ]);
  const wearRepo = new InMemoryWearRepository();
  const gameStates = new InMemoryGameStateRepository();
  // One world, enough for the game's world list.
  const worldRepo: WorldRepository = {
    listServers: async () => [{ id: 1, name: "Shadown", status: "online", createdAt: new Date(0), recordPlayersOnline: 0 }],
  };
  const duelRepo = new InMemoryDuelRepository((id) => {
    const p = playerRepo.players.find((x) => x.id === id);
    return { name: p?.name ?? `#${id}`, level: p?.level ?? 1, vocation: p?.vocationName ?? null };
  });
  const loyaltyRepo = new InMemoryLoyaltyRepository();
  const feedbackRepo = new InMemoryFeedbackRepository();
  const skillRepo = new InMemorySkillRepository(playerRepo.players);
  const lootFilterRepo = new InMemoryLootFilterRepository();
  const friendRepo = new InMemoryFriendRepository(playerRepo.players);
  const questRepo = new InMemoryQuestRepository(TEST_STORY, async (id) => goldRepo.ledger.filter((l) => l.playerId === id && l.reason === "quest").map((l) => l.ref!));
  const outfitRepo = new InMemoryOutfitRepository(playerRepo.players);
  stores.push(users, playerRepo, stageRepo, gemRepo, goldRepo, bankRepo, dustRepo, itemsRepo, marketRepo, forgeRepo, enchantmentRepo, wearRepo, guildRepo,
    dailyTaskRepo, staminaRepo, trainingRepo, duelRepo, loyaltyRepo, outfitRepo, vipRepo, gemOfferRepo, gemOrderRepo, bestiaryRepo,
    skillRepo, lootFilterRepo, friendRepo);
  const rememberedRepo = new InMemoryRememberedLoginRepository();
  const services = createServices({
    users, resetCodes, remembered: rememberedRepo, bans: new InMemoryBanRepository(users, playerRepo), players: playerRepo, gameStates,
    items: itemsRepo, lootTables, vocations, world: worldRepo, market: marketRepo, ranking: new InMemoryRankingRepository(() => playerRepo.players),
    stages: stageRepo, gems: gemRepo, gold: goldRepo, dailyTasks: dailyTaskRepo, dailyCreatures: new InMemoryDailyCreatureRepository(),
    enchantments: enchantmentRepo, wear: wearRepo, outfits: outfitRepo, loyalty: loyaltyRepo, feedback: feedbackRepo, dust: dustRepo, forge: forgeRepo,
    duels: duelRepo, offline: trainingRepo, stamina: staminaRepo, bank: bankRepo, content, guilds: guildRepo,
    vip: vipRepo, gemOffers: gemOfferRepo, gemOrders: gemOrderRepo, bestiary: bestiaryRepo,
    skills: skillRepo, lootFilter: lootFilterRepo, friends: friendRepo, quests: questRepo,
    updates: { latest: async () => [{ date: new Date(0), text: "Versão nova\n Uma coisa\n\nOutra" }] },
  }, {
    uow, hasher, mailer, payments, now: options.clock, log: silentLog,
    rolls: { loot: options.lootRoll, forge: options.forgeRoll, chest: options.chestRoll, roulette: options.rouletteRoll, duel: options.duelRoll },
  });
  // Most tests count gems exactly; the boss of the day would add its own.
  if (!options.dailyBoss) services.dailyBoss.recordRun = async () => ({ gained: 0, balance: null });
  const app = await buildApp({
    env: {
      CORS_ORIGIN: "*", JWT_SECRET: "test-secret-with-enough-length", NODE_ENV: "test",
      TRUST_PROXY: options.trustProxy ?? false, AUTH_RATE_LIMIT: options.authRateLimit ?? 1_000, ACCOUNTS_PER_ADDRESS: options.accountsPerAddress ?? 1_000,
    },
    services,
    clock: options.clock,
  });
  const { players, stages, raidRewards, wear, gold, playerItems, loot, duels } = services;
  return { app, rememberedRepo, players, stages, raidRewards, lootTables, users, playerRepo, stageRepo, mailer, resetCodes, gemRepo, guildRepo, forgeRepo, dustRepo, enchantmentRepo, wearRepo, wear, dailyTaskRepo, gold, goldRepo, gameStates, itemsRepo, playerItems, loot, duelRepo, duels, loyaltyRepo, feedbackRepo, marketRepo, bestiaryRepo, skillRepo, payments, services };
}
