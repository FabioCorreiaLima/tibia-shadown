import type { Db } from "./database/pool.js";
import { PgUnitOfWork } from "./database/unit-of-work.js";
import { DjangoPasswordHasher } from "./shared/security/django-password.js";
import { AuthService } from "./modules/auth/auth.service.js";
import { PgUserRepository } from "./modules/auth/user.pg-repository.js";
import { PgPasswordResetRepository } from "./modules/auth/password-reset.pg-repository.js";
import { PasswordResetService } from "./modules/auth/password-reset.service.js";
import type { Mailer } from "./shared/mail/mailer.js";
import { PgPlayerRepository } from "./modules/players/player.pg-repository.js";
import { PlayerService } from "./modules/players/player.service.js";
import { PgGameStateRepository } from "./modules/game-state/game-state.pg-repository.js";
import { GameStateService } from "./modules/game-state/game-state.service.js";
import { PgInventoryRepository } from "./modules/inventory/inventory.pg-repository.js";
import { InventoryService } from "./modules/inventory/inventory.service.js";
import { PgPlayerItemsRepository } from "./modules/inventory/player-items.pg-repository.js";
import { PlayerItemsService } from "./modules/inventory/player-items.service.js";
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
import { EnchantmentService } from "./modules/enchantments/enchantment.service.js";
import { PgOutfitRepository } from "./modules/outfits/outfit.pg-repository.js";
import { OutfitService } from "./modules/outfits/outfit.service.js";
import { PgLoyaltyRepository } from "./modules/loyalty/loyalty.pg-repository.js";
import { LoyaltyService } from "./modules/loyalty/loyalty.service.js";
import { PgForgeRepository } from "./modules/forge/forge.pg-repository.js";
import { ForgeService } from "./modules/forge/forge.service.js";
import { PgDuelRepository } from "./modules/duels/duel.pg-repository.js";
import { DuelService } from "./modules/duels/duel.service.js";
import { PgIdleTrainingRepository } from "./modules/idle-training/idle-training.pg-repository.js";
import { IdleTrainingService } from "./modules/idle-training/idle-training.service.js";
import { DailyBossService } from "./modules/daily-boss/daily-boss.service.js";
import { PgContentRepository } from "./modules/content/content.pg-repository.js";
import { ContentService } from "./modules/content/content.service.js";
import { GuildService } from "./modules/guilds/guild.service.js";
import { EmailGmList } from "./modules/players/gm.js";
import { PgGuildRepository } from "./modules/guilds/guild.pg-repository.js";
import type { GuildRepository } from "./modules/guilds/guild.repository.js";

/**
 * Everything the routes need. Required parts carry the game's core flow;
 * the catalog parts are optional so tests can build only what they check.
 */
export interface AppServices {
  auth: AuthService;
  resets?: PasswordResetService;
  players: PlayerService;
  gameState: GameStateService;
  stages: StageService;
  gems: GemService;
  gold?: GoldService;
  dailyTasks?: DailyTaskService;
  dailyCreature?: DailyCreatureService;
  idleTraining?: IdleTrainingService;
  dailyBoss?: DailyBossService;
  forge?: ForgeService;
  enchantments?: EnchantmentService;
  outfits?: OutfitService;
  loyalty?: LoyaltyService;
  inventory?: InventoryService;
  /** The bag and gear the game plays with, kept in home_inventoryitem and home_equipmentitem. */
  playerItems?: PlayerItemsService;
  items?: ItemService;
  vocations?: VocationRepository;
  world?: WorldService;
  npcs?: NpcService;
  monsters?: MonsterService;
  spells?: SpellRepository;
  market?: MarketService;
  ranking?: RankingService;
  duels?: DuelService;
  /** Replaced in tests; the timed events read it. */
  clock?: () => number;
  content?: ContentService;
  guilds?: GuildRepository;
  guildService?: GuildService;
}

/** Wires the PostgreSQL repositories into the services. The only place that knows both. */
export function createServices(db: Db, mailer: Mailer, gmEmails: readonly string[] = []): AppServices {
  const uow = new PgUnitOfWork(db);
  const users = new PgUserRepository(db);
  const hasher = new DjangoPasswordHasher();
  const players = new PlayerService(new PgPlayerRepository(db), uow, new EmailGmList(gmEmails, (id) => users.emailOfAccount(id)));
  const spells = new PgSpellRepository(db);
  const gems = new GemService(new PgGemRepository(db), players);
  const dailyTasks = new DailyTaskService(new PgDailyTaskRepository(db), players, gems);
  const idleTraining = new IdleTrainingService(new PgIdleTrainingRepository(db), players);
  const stageRepo = new PgStageRepository(db);
  const dailyBoss = new DailyBossService(stageRepo, players, gems);
  const content = new ContentService(new PgContentRepository(db));
  const playerItems = new PlayerItemsService(new PgPlayerItemsRepository(db), players, content, new PgLootTableRepository(db));
  const gold = new GoldService(new PgGoldRepository(db), players, content, Date.now, playerItems, uow);
  const gameStates = new PgGameStateRepository(db);
  const guildRepo = new PgGuildRepository(db);
  const enchantments = new EnchantmentService(new PgEnchantmentRepository(db), players, gold, playerItems, Date.now, uow);
  const loyalty = new LoyaltyService(new PgLoyaltyRepository(db), players);
  const forge = new ForgeService(new PgForgeRepository(db), players, gold, content, undefined, playerItems, uow);
  return {
    auth: new AuthService(users, hasher, uow),
    resets: new PasswordResetService(users, new PgPasswordResetRepository(db), hasher, mailer, uow),
    players,
    gameState: new GameStateService(gameStates, players),
    stages: new StageService(stageRepo, players, gems, Date.now, dailyTasks, idleTraining, dailyBoss, gold, playerItems, loyalty),
    gems,
    gold,
    dailyTasks,
    dailyCreature: new DailyCreatureService(new PgDailyCreatureRepository(db)),
    idleTraining,
    dailyBoss,
    enchantments,
    forge,
    loyalty,
    outfits: new OutfitService(new PgOutfitRepository(db), players, gems),
    duels: new DuelService(new PgDuelRepository(db), players, playerItems, content, gold, forge, enchantments),
    playerItems,
    inventory: new InventoryService(new PgInventoryRepository(db), spells, players),
    items: new ItemService(new PgItemRepository(db)),
    vocations: new PgVocationRepository(db),
    world: new WorldService(new PgWorldRepository(db)),
    npcs: new NpcService(new PgNpcRepository(db)),
    monsters: new MonsterService(new PgMonsterRepository(db)),
    spells,
    market: new MarketService(new PgMarketRepository(db), players, gems, content, Date.now, gold, playerItems, uow),
    ranking: new RankingService(new PgRankingRepository(db), players),
    content,
    guilds: guildRepo,
    guildService: new GuildService(guildRepo, players, gems, uow),
  };
}
