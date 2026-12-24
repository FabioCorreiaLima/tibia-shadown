import { RouletteService } from "../src/modules/roulette/roulette.service.js";
import { InMemoryRememberedLoginRepository } from "../src/modules/auth/remembered-login.memory-repository.js";
import { RememberedLoginService } from "../src/modules/auth/remembered-login.service.js";
import { buildApp } from "../src/app.js";
import { InMemoryGoldRepository } from "../src/modules/gold/gold.memory-repository.js";
import { InMemoryPlayerItemsRepository } from "../src/modules/inventory/player-items.memory-repository.js";
import { LootService } from "../src/modules/inventory/loot.service.js";
import { PlayerItemsService } from "../src/modules/inventory/player-items.service.js";
import { InMemoryLootTableRepository } from "../src/modules/inventory/loot-table.memory-repository.js";
import { GoldService } from "../src/modules/gold/gold.service.js";
import type { AppServices } from "../src/container.js";
import { silentLog } from "../src/shared/log.js";
import { MemoryUnitOfWork, type Snapshottable } from "../src/database/unit-of-work.js";
import { AuthService } from "../src/modules/auth/auth.service.js";
import { InMemoryUserRepository } from "../src/modules/auth/user.memory-repository.js";
import { InMemoryGameStateRepository } from "../src/modules/game-state/game-state.memory-repository.js";
import { GameStateService } from "../src/modules/game-state/game-state.service.js";
import { InMemoryPlayerRepository } from "../src/modules/players/player.memory-repository.js";
import { PlayerService } from "../src/modules/players/player.service.js";
import { InMemoryStageRepository } from "../src/modules/stages/stage.memory-repository.js";
import { StageService } from "../src/modules/stages/stage.service.js";
import { InMemoryGemRepository } from "../src/modules/gems/gem.memory-repository.js";
import { GemService } from "../src/modules/gems/gem.service.js";
import { InMemoryDailyTaskRepository } from "../src/modules/daily-tasks/daily-task.memory-repository.js";
import { DailyTaskService } from "../src/modules/daily-tasks/daily-task.service.js";
import { InMemoryDailyCreatureRepository } from "../src/modules/daily-creature/daily-creature.memory-repository.js";
import { DailyCreatureService } from "../src/modules/daily-creature/daily-creature.service.js";
import { InMemoryWearRepository } from "../src/modules/wear/wear.memory-repository.js";
import { WearService } from "../src/modules/wear/wear.service.js";
import { InMemoryEnchantmentRepository } from "../src/modules/enchantments/enchantment.memory-repository.js";
import { EnchantmentService } from "../src/modules/enchantments/enchantment.service.js";
import { InMemoryOutfitRepository } from "../src/modules/outfits/outfit.memory-repository.js";
import { OutfitService } from "../src/modules/outfits/outfit.service.js";
import { InMemoryFeedbackRepository } from "../src/modules/feedback/feedback.memory-repository.js";
import { FeedbackService } from "../src/modules/feedback/feedback.service.js";
import { InMemoryLoyaltyRepository } from "../src/modules/loyalty/loyalty.memory-repository.js";
import { LoyaltyService } from "../src/modules/loyalty/loyalty.service.js";
import { InMemoryBankRepository } from "../src/modules/bank/bank.memory-repository.js";
import { BankService } from "../src/modules/bank/bank.service.js";
import { ChestService } from "../src/modules/chests/chest.service.js";
import { InMemoryDustRepository } from "../src/modules/forge/dust.memory-repository.js";
import { InMemoryForgeRepository } from "../src/modules/forge/forge.memory-repository.js";
import { ForgeService } from "../src/modules/forge/forge.service.js";
import { InMemoryMarketRepository } from "../src/modules/market/market.memory-repository.js";
import { MarketService } from "../src/modules/market/market.service.js";
import { InMemoryRankingRepository } from "../src/modules/ranking/ranking.memory-repository.js";
import { RankingService } from "../src/modules/ranking/ranking.service.js";
import { InMemoryDuelRepository } from "../src/modules/duels/duel.memory-repository.js";
import { DuelService } from "../src/modules/duels/duel.service.js";
import { InMemoryIdleTrainingRepository } from "../src/modules/idle-training/idle-training.memory-repository.js";
import { InMemoryStaminaRepository } from "../src/modules/stamina/stamina.memory-repository.js";
import { StaminaService } from "../src/modules/stamina/stamina.service.js";
import { IdleTrainingService } from "../src/modules/idle-training/idle-training.service.js";
import { DailyBossService } from "../src/modules/daily-boss/daily-boss.service.js";
import { DjangoPasswordHasher } from "../src/shared/security/django-password.js";
import { InMemoryPasswordResetRepository } from "../src/modules/auth/password-reset.repository.js";
import { PasswordResetService } from "../src/modules/auth/password-reset.service.js";
import { MemoryMailer } from "../src/shared/mail/mailer.js";
import type { Mailer } from "../src/shared/mail/mailer.js";
import type { VocationRepository } from "../src/modules/vocations/vocation.repository.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { ContentService } from "../src/modules/content/content.service.js";
import { GuildService } from "../src/modules/guilds/guild.service.js";
import { InMemoryGuildRepository } from "../src/modules/guilds/guild.memory-repository.js";
import { InventoryService } from "../src/modules/inventory/inventory.service.js";
import { ItemService } from "../src/modules/items/item.service.js";
import { MonsterService } from "../src/modules/monsters/monster.service.js";
import { NpcService } from "../src/modules/npcs/npc.service.js";
import { RaidRewardService } from "../src/modules/raid/raid-reward.service.js";
import type { SpellRepository } from "../src/modules/spells/spell.repository.js";
import { WorldService } from "../src/modules/world/world.service.js";
import type { WorldRepository } from "../src/modules/world/world.repository.js";

/** The tables the game doesn't read, with nothing in them. */
function emptyCatalogs(players: PlayerService) {
  const nothing = { items: [], page: 1, pageSize: 30, total: 0 };
  const spells: SpellRepository = { list: async () => [], listForPlayer: async () => [] };
  return {
    spells,
    items: new ItemService({ list: async () => nothing, findById: async () => null, listTypes: async () => [] }),
    npcs: new NpcService({ list: async () => [], findById: async () => null, findTrade: async (npcId) => ({ npcId, buys: [], sells: [] }) }),
    monsters: new MonsterService({ list: async () => nothing, findById: async () => null, listLoot: async () => [] }),
    inventory: new InventoryService({ findBag: async () => ({ inventoryId: null, slots: 0, items: [] }), findEquipment: async () => [] }, spells, players),
  };
}

/** Builds the real app on top of in-memory repositories. */
export async function buildTestApp(options: { authRateLimit?: number; trustProxy?: boolean; clock?: () => number; mailer?: Mailer; content?: InMemoryContentRepository; dailyBoss?: boolean; forgeRoll?: () => number; chestRoll?: (max: number) => number; rouletteRoll?: (max: number) => number; lootRoll?: (max: number) => number; duelRoll?: (max: number) => number; stageFamily?: string; startLevel?: number } = {}) {
  // Every change that takes more than one step undoes them all on failure, as one database transaction would.
  const stores: Snapshottable[] = [];
  const uow = new MemoryUnitOfWork(stores);
  const users = new InMemoryUserRepository();
  const playerRepo = new InMemoryPlayerRepository(new Map([[1, "Knight"], [2, "Sorcerer"], [3, "Paladin"], [4, "Druid"]]));
  playerRepo.startLevel = options.startLevel ?? playerRepo.startLevel;
  const players = new PlayerService(playerRepo, uow);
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
  const gemRepo = new InMemoryGemRepository((id) => playerRepo.players.find((p) => p.id === id)?.accountId ?? -id);
  const gems = new GemService(gemRepo, players);
  const dailyTaskRepo = new InMemoryDailyTaskRepository();
  const dailyTasks = new DailyTaskService(dailyTaskRepo, players, gems, uow, options.clock);
  const staminaRepo = new InMemoryStaminaRepository();
  const stamina = new StaminaService(staminaRepo, players, uow, options.clock);
  const trainingRepo = new InMemoryIdleTrainingRepository();
  const dailyBoss = new DailyBossService(stageRepo, players, gems, options.clock);
  const guildRepo = new InMemoryGuildRepository();
  const content = new ContentService(options.content ?? new InMemoryContentRepository());
  const goldRepo = new InMemoryGoldRepository(options.clock);
  const itemsRepo = new InMemoryPlayerItemsRepository();
  const dustRepo = new InMemoryDustRepository();
  const bankRepo = new InMemoryBankRepository(options.clock);
  const forgeRepo = new InMemoryForgeRepository();
  const enchantmentRepo = new InMemoryEnchantmentRepository();
  const marketRepo = new InMemoryMarketRepository(async (id) => (await playerRepo.findById(id))?.name ?? `#${id}`, options.clock);
  // Every item in every list: the level of the stage alone decides what falls.
  const anyItem = Object.entries((await content.get()).items).filter(([, i]) => !["material", "backpack", "key"].includes(i.type))
    .map(([id]) => ({ id, weight: 1, min: 1, max: 1 }));
  const lootTables = new InMemoryLootTableRepository([
    { key: "skeleton", name: "Esqueleto", family: options.stageFamily ?? "", boss: false, quantity: 1, items: anyItem },
    { key: "thorn_matriarch", name: "Matriarca dos Espinhos", family: "boss", boss: true, quantity: 1, items: anyItem },
  ]);
  const wearRepo = new InMemoryWearRepository();
  const playerItems = new PlayerItemsService(itemsRepo, players, content, wearRepo, options.lootRoll);
  const loot = new LootService(content, lootTables, options.lootRoll);
  const gold = new GoldService(goldRepo, players, content, playerItems, uow, options.clock);
  const gameStates = new InMemoryGameStateRepository();
  const forge = new ForgeService(forgeRepo, players, gold, dustRepo, content, playerItems, uow, options.forgeRoll);
  // One world and no cities, enough for the game's world list.
  const worldRepo: WorldRepository = {
    listServers: async () => [{ id: 1, name: "Shadown", status: "online", createdAt: new Date(0), recordPlayersOnline: 0 }],
    listCities: async () => [],
    listLocations: async () => [],
    findLocation: async () => null,
    listLocationMonsters: async () => [],
  };
  const enchantments = new EnchantmentService(enchantmentRepo, players, gold, playerItems, uow, options.clock);
  const wear = new WearService(wearRepo, players, content, playerItems, gold, enchantments, uow);
  const duelRepo = new InMemoryDuelRepository((id) => {
    const p = playerRepo.players.find((x) => x.id === id);
    return { name: p?.name ?? `#${id}`, level: p?.level ?? 1, vocation: p?.vocationName ?? null };
  });
  const duels = new DuelService(duelRepo, players, playerItems, content, gold, forge, enchantments, uow, options.clock, options.duelRoll);
  const loyaltyRepo = new InMemoryLoyaltyRepository();
  const loyalty = new LoyaltyService(loyaltyRepo, players, options.clock);
  const feedbackRepo = new InMemoryFeedbackRepository();
  const outfitRepo = new InMemoryOutfitRepository(playerRepo.players);
  const outfits = new OutfitService(outfitRepo, players, gems, uow);
  const dailyCreature = new DailyCreatureService(new InMemoryDailyCreatureRepository(), lootTables, options.clock);
  stores.push(users, playerRepo, stageRepo, gemRepo, goldRepo, bankRepo, dustRepo, itemsRepo, marketRepo, forgeRepo, enchantmentRepo, wearRepo, guildRepo,
    dailyTaskRepo, staminaRepo, trainingRepo, duelRepo, loyaltyRepo, outfitRepo);
  const auth = new AuthService(users, hasher, uow, () => new Date((options.clock ?? Date.now)()));
  const rememberedRepo = new InMemoryRememberedLoginRepository();
  const stages = new StageService({
    stages: stageRepo, players, gems, gold, items: playerItems, loot, wear, dailyTasks, dailyCreature, offline: trainingRepo, stamina, loyalty,
    dailyBoss: options.dailyBoss ? dailyBoss : undefined, uow, now: options.clock, log: silentLog,
  });
  const services: AppServices = {
    ...emptyCatalogs(players),
    auth,
    remembered: new RememberedLoginService(rememberedRepo, auth, options.clock),
    resets: new PasswordResetService(users, resetCodes, hasher, mailer, uow, options.clock, silentLog),
    players,
    gameState: new GameStateService(gameStates, players),
    stages,
    gems,
    gold,
    bank: new BankService(bankRepo, players, gold, uow, options.clock),
    chests: new ChestService(players, content, playerItems, gold, dustRepo, uow, options.chestRoll),
    roulette: new RouletteService(players, playerItems, gold, gems, dustRepo, uow, options.clock, options.rouletteRoll),
    dailyTasks,
    dailyCreature,
    idleTraining: new IdleTrainingService({
      sessions: trainingRepo, players, runs: stageRepo, stages, stamina, gold, items: playerItems, loot, wear, uow, now: options.clock,
    }),
    stamina,
    dailyBoss,
    vocations,
    content,
    forge,
    ranking: new RankingService(new InMemoryRankingRepository(() => playerRepo.players), players),
    market: new MarketService(marketRepo, players, gems, gold, playerItems, content, uow, options.clock),
    enchantments,
    wear,
    duels,
    outfits,
    loyalty,
    feedback: new FeedbackService(feedbackRepo, players, options.clock),
    playerItems,
    loot,
    guilds: new GuildService(guildRepo, players, gems, uow),
    raidRewards: new RaidRewardService(players, gold, gems, wear, uow),
    world: new WorldService(worldRepo),
  };
  const app = await buildApp({
    env: {
      CORS_ORIGIN: "*", JWT_SECRET: "test-secret-with-enough-length", NODE_ENV: "test",
      TRUST_PROXY: options.trustProxy ?? false, AUTH_RATE_LIMIT: options.authRateLimit ?? 1_000,
    },
    services,
    clock: options.clock,
  });
  return { app, rememberedRepo, players, stages: services.stages, lootTables, users, playerRepo, stageRepo, mailer, resetCodes, gemRepo, guildRepo, forgeRepo, dustRepo, enchantmentRepo, wearRepo, wear, dailyTaskRepo, gold, goldRepo, gameStates, itemsRepo, playerItems, loot, duelRepo, duels, loyaltyRepo, feedbackRepo, marketRepo };
}
