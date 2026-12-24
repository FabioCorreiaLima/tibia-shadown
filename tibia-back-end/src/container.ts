import type { Db } from "./database/pool.js";
import { PgUnitOfWork } from "./database/unit-of-work.js";
import { DjangoPasswordHasher } from "./shared/security/django-password.js";
import { AuthService } from "./modules/auth/auth.service.js";
import { PgUserRepository } from "./modules/auth/user.pg-repository.js";
import { PgPasswordResetRepository } from "./modules/auth/password-reset.pg-repository.js";
import { PgRememberedLoginRepository } from "./modules/auth/remembered-login.pg-repository.js";
import { RememberedLoginService } from "./modules/auth/remembered-login.service.js";
import { PasswordResetService } from "./modules/auth/password-reset.service.js";
import type { Mailer } from "./shared/mail/mailer.js";
import { PgPlayerRepository } from "./modules/players/player.pg-repository.js";
import { PlayerService } from "./modules/players/player.service.js";
import { PgGameStateRepository } from "./modules/game-state/game-state.pg-repository.js";
import { GameStateService } from "./modules/game-state/game-state.service.js";
import { PgInventoryRepository } from "./modules/inventory/inventory.pg-repository.js";
import { InventoryService } from "./modules/inventory/inventory.service.js";
import { PgPlayerItemsRepository } from "./modules/inventory/player-items.pg-repository.js";
import { LootService } from "./modules/inventory/loot.service.js";
import { PlayerItemsService } from "./modules/inventory/player-items.service.js";
import { CachedLootTableRepository } from "./modules/inventory/loot-table.cached-repository.js";
import { PgLootTableRepository } from "./modules/inventory/loot-table.pg-repository.js";
import { PgItemRepository } from "./modules/items/item.pg-repository.js";
import { ItemService } from "./modules/items/item.service.js";
import { PgVocationRepository } from "./modules/vocations/vocation.repository.js";
import type { VocationRepository } from "./modules/vocations/vocation.repository.js";
import { PgWorldRepository } from "./modules/world/world.pg-repository.js";
import { WorldService } from "./modules/world/world.service.js";
import { PgNpcRepository } from "./modules/npcs/npc.pg-repository.js";
import { NpcService } from "./modules/npcs/npc.service.js";
import { PgMonsterRepository } from "./modules/monsters/monster.pg-repository.js";
import { MonsterService } from "./modules/monsters/monster.service.js";
import { PgSpellRepository } from "./modules/spells/spell.pg-repository.js";
import type { SpellRepository } from "./modules/spells/spell.repository.js";
import { PgMarketRepository } from "./modules/market/market.pg-repository.js";
import { MarketService } from "./modules/market/market.service.js";
import { PgRankingRepository } from "./modules/ranking/ranking.pg-repository.js";
import { RankingService } from "./modules/ranking/ranking.service.js";
import { PgStageRepository } from "./modules/stages/stage.pg-repository.js";
import { StageService } from "./modules/stages/stage.service.js";
import { PgGemRepository } from "./modules/gems/gem.pg-repository.js";
import { GemService } from "./modules/gems/gem.service.js";
import { PgGoldRepository } from "./modules/gold/gold.pg-repository.js";
import { GoldService } from "./modules/gold/gold.service.js";
import { PgDailyTaskRepository } from "./modules/daily-tasks/daily-task.pg-repository.js";
import { DailyTaskService } from "./modules/daily-tasks/daily-task.service.js";
import { PgDailyCreatureRepository } from "./modules/daily-creature/daily-creature.pg-repository.js";
import { DailyCreatureService } from "./modules/daily-creature/daily-creature.service.js";
import { PgEnchantmentRepository } from "./modules/enchantments/enchantment.pg-repository.js";
import { PgWearRepository } from "./modules/wear/wear.pg-repository.js";
import { WearService } from "./modules/wear/wear.service.js";
import { EnchantmentService } from "./modules/enchantments/enchantment.service.js";
import { PgOutfitRepository } from "./modules/outfits/outfit.pg-repository.js";
import { OutfitService } from "./modules/outfits/outfit.service.js";
import { PgLoyaltyRepository } from "./modules/loyalty/loyalty.pg-repository.js";
import { LoyaltyService } from "./modules/loyalty/loyalty.service.js";
import { PgFeedbackRepository } from "./modules/feedback/feedback.pg-repository.js";
import { FeedbackService } from "./modules/feedback/feedback.service.js";
import { PgDustRepository } from "./modules/forge/dust.pg-repository.js";
import { PgForgeRepository } from "./modules/forge/forge.pg-repository.js";
import { ForgeService } from "./modules/forge/forge.service.js";
import { PgDuelRepository } from "./modules/duels/duel.pg-repository.js";
import { DuelService } from "./modules/duels/duel.service.js";
import { PgIdleTrainingRepository } from "./modules/idle-training/idle-training.pg-repository.js";
import { IdleTrainingService } from "./modules/idle-training/idle-training.service.js";
import { PgStaminaRepository } from "./modules/stamina/stamina.pg-repository.js";
import { StaminaService } from "./modules/stamina/stamina.service.js";
import { DailyBossService } from "./modules/daily-boss/daily-boss.service.js";
import { PgBankRepository } from "./modules/bank/bank.pg-repository.js";
import { BankService } from "./modules/bank/bank.service.js";
import { RouletteService } from "./modules/roulette/roulette.service.js";
import { ChestService } from "./modules/chests/chest.service.js";
import { PgContentRepository } from "./modules/content/content.pg-repository.js";
import { ContentService } from "./modules/content/content.service.js";
import { GuildService } from "./modules/guilds/guild.service.js";
import { PgGuildRepository } from "./modules/guilds/guild.pg-repository.js";
import { RaidRewardService } from "./modules/raid/raid-reward.service.js";

/** Everything the routes and the online world need. */
export interface AppServices {
  auth: AuthService;
  resets: PasswordResetService;
  remembered: RememberedLoginService;
  players: PlayerService;
  gameState: GameStateService;
  stages: StageService;
  gems: GemService;
  gold: GoldService;
  bank: BankService;
  chests: ChestService;
  roulette: RouletteService;
  dailyTasks: DailyTaskService;
  dailyCreature: DailyCreatureService;
  idleTraining: IdleTrainingService;
  stamina: StaminaService;
  dailyBoss: DailyBossService;
  forge: ForgeService;
  enchantments: EnchantmentService;
  wear: WearService;
  outfits: OutfitService;
  loyalty: LoyaltyService;
  feedback: FeedbackService;
  inventory: InventoryService;
  /** The bag and gear the game plays with, kept in home_inventoryitem and home_equipmentitem. */
  playerItems: PlayerItemsService;
  loot: LootService;
  items: ItemService;
  vocations: VocationRepository;
  world: WorldService;
  npcs: NpcService;
  monsters: MonsterService;
  spells: SpellRepository;
  market: MarketService;
  ranking: RankingService;
  duels: DuelService;
  content: ContentService;
  guilds: GuildService;
  raidRewards: RaidRewardService;
}

/** Wires the PostgreSQL repositories into the services. The only place that knows both. */
export function createServices(db: Db, mailer: Mailer): AppServices {
  const uow = new PgUnitOfWork(db);
  const users = new PgUserRepository(db);
  const hasher = new DjangoPasswordHasher();
  const auth = new AuthService(users, hasher, uow);
  const players = new PlayerService(new PgPlayerRepository(db), uow);
  const spells = new PgSpellRepository(db);
  const gems = new GemService(new PgGemRepository(db), players);
  const dailyTasks = new DailyTaskService(new PgDailyTaskRepository(db), players, gems, uow);
  const stageRepo = new PgStageRepository(db);
  const stamina = new StaminaService(new PgStaminaRepository(db), players, uow);
  const offline = new PgIdleTrainingRepository(db);
  const dailyBoss = new DailyBossService(stageRepo, players, gems);
  const content = new ContentService(new PgContentRepository(db));
  const lootTables = new CachedLootTableRepository(new PgLootTableRepository(db));
  const wearRepo = new PgWearRepository(db);
  const playerItems = new PlayerItemsService(new PgPlayerItemsRepository(db), players, content, wearRepo);
  const loot = new LootService(content, lootTables);
  const dailyCreature = new DailyCreatureService(new PgDailyCreatureRepository(db), lootTables);
  const gold = new GoldService(new PgGoldRepository(db), players, content, playerItems, uow);
  const gameStates = new PgGameStateRepository(db);
  const enchantments = new EnchantmentService(new PgEnchantmentRepository(db), players, gold, playerItems, uow);
  const wear = new WearService(wearRepo, players, content, playerItems, gold, enchantments, uow);
  const loyalty = new LoyaltyService(new PgLoyaltyRepository(db), players);
  const dust = new PgDustRepository(db);
  const forge = new ForgeService(new PgForgeRepository(db), players, gold, dust, content, playerItems, uow);
  const stages = new StageService({
    stages: stageRepo, players, gems, gold, items: playerItems, loot, wear, dailyTasks, dailyCreature, dailyBoss, offline, stamina, loyalty, uow,
  });
  return {
    auth,
    remembered: new RememberedLoginService(new PgRememberedLoginRepository(db), auth),
    resets: new PasswordResetService(users, new PgPasswordResetRepository(db), hasher, mailer, uow),
    players,
    gameState: new GameStateService(gameStates, players),
    stages,
    gems,
    gold,
    bank: new BankService(new PgBankRepository(db), players, gold, uow),
    chests: new ChestService(players, content, playerItems, gold, dust, uow),
    roulette: new RouletteService(players, playerItems, gold, gems, dust, uow),
    dailyTasks,
    dailyCreature,
    idleTraining: new IdleTrainingService({ sessions: offline, players, runs: stageRepo, stages, stamina, gold, items: playerItems, loot, wear, uow }),
    stamina,
    dailyBoss,
    enchantments,
    wear,
    forge,
    loyalty,
    feedback: new FeedbackService(new PgFeedbackRepository(db), players),
    outfits: new OutfitService(new PgOutfitRepository(db), players, gems, uow),
    duels: new DuelService(new PgDuelRepository(db), players, playerItems, content, gold, forge, enchantments, uow),
    playerItems,
    loot,
    inventory: new InventoryService(new PgInventoryRepository(db), spells, players),
    items: new ItemService(new PgItemRepository(db)),
    vocations: new PgVocationRepository(db),
    world: new WorldService(new PgWorldRepository(db)),
    npcs: new NpcService(new PgNpcRepository(db)),
    monsters: new MonsterService(new PgMonsterRepository(db)),
    spells,
    market: new MarketService(new PgMarketRepository(db), players, gems, gold, playerItems, content, uow),
    ranking: new RankingService(new PgRankingRepository(db), players),
    content,
    guilds: new GuildService(new PgGuildRepository(db), players, gems, uow),
    raidRewards: new RaidRewardService(players, gold, gems, wear, uow),
  };
}
