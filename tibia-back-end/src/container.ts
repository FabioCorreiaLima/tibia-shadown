import type { UnitOfWork } from "./database/unit-of-work.js";
import type { Repositories } from "./repositories.js";
import type { Roll } from "./shared/chance.js";
import type { Log } from "./shared/log.js";
import type { PasswordHasher } from "./shared/security/django-password.js";
import { SessionGuard } from "./modules/auth/session-guard.js";
import { SignUpService } from "./modules/auth/sign-up.service.js";
import { StageAccess } from "./modules/stages/stage-access.js";
import type { VocationRepository } from "./modules/vocations/vocation.repository.js";
import { AuthService } from "./modules/auth/auth.service.js";
import { RememberedLoginService } from "./modules/auth/remembered-login.service.js";
import { PasswordResetService } from "./modules/auth/password-reset.service.js";
import { BanService } from "./modules/bans/ban.service.js";
import type { Mailer } from "./shared/mail/mailer.js";
import { PlayerService } from "./modules/players/player.service.js";
import { GameStateService } from "./modules/game-state/game-state.service.js";
import { LootService } from "./modules/inventory/loot.service.js";
import { PlayerItemsService } from "./modules/inventory/player-items.service.js";
import { WorldService } from "./modules/world/world.service.js";
import { MarketService } from "./modules/market/market.service.js";
import { RankingService } from "./modules/ranking/ranking.service.js";
import { StageCatalog } from "./modules/stages/stage-catalog.js";
import { StageService } from "./modules/stages/stage.service.js";
import { GemService } from "./modules/gems/gem.service.js";
import { GoldService } from "./modules/gold/gold.service.js";
import { DailyTaskService } from "./modules/daily-tasks/daily-task.service.js";
import { DailyCreatureService } from "./modules/daily-creature/daily-creature.service.js";
import { WearService } from "./modules/wear/wear.service.js";
import { EnchantmentService } from "./modules/enchantments/enchantment.service.js";
import { OutfitService } from "./modules/outfits/outfit.service.js";
import { LoyaltyService } from "./modules/loyalty/loyalty.service.js";
import { FeedbackService } from "./modules/feedback/feedback.service.js";
import { ForgeService } from "./modules/forge/forge.service.js";
import { DuelService } from "./modules/duels/duel.service.js";
import { IdleTrainingService } from "./modules/idle-training/idle-training.service.js";
import { BestiaryService } from "./modules/bestiary/bestiary.service.js";
import { GemExchangeService } from "./modules/gem-exchange/gem-exchange.service.js";
import { PotionService } from "./modules/potions/potion.service.js";
import { GemShopService } from "./modules/gem-shop/gem-shop.service.js";
import type { PaymentGateway } from "./modules/gem-shop/payment-gateway.js";
import { VipService } from "./modules/vip/vip.service.js";
import { StaminaService } from "./modules/stamina/stamina.service.js";
import { DailyBossService } from "./modules/daily-boss/daily-boss.service.js";
import { BankService } from "./modules/bank/bank.service.js";
import { RouletteService } from "./modules/roulette/roulette.service.js";
import { ChestService } from "./modules/chests/chest.service.js";
import { ContentService } from "./modules/content/content.service.js";
import { GuildService } from "./modules/guilds/guild.service.js";
import { SkillService } from "./modules/skills/skill.service.js";
import { LootFilterService } from "./modules/loot-filter/loot-filter.service.js";
import { QuestService } from "./modules/quests/quest.service.js";
import { FriendService } from "./modules/friends/friend.service.js";
import { UpdateService } from "./modules/updates/update.service.js";
import { RaidRewardService } from "./modules/raid/raid-reward.service.js";

/** Everything the routes and the online world need. */
export interface AppServices {
  auth: AuthService;
  sessions: SessionGuard;
  signUp: SignUpService;
  resets: PasswordResetService;
  remembered: RememberedLoginService;
  bans: BanService;
  players: PlayerService;
  gameState: GameStateService;
  stages: StageService;
  stageCatalog: StageCatalog;
  stageAccess: StageAccess;
  gems: GemService;
  gold: GoldService;
  bank: BankService;
  chests: ChestService;
  roulette: RouletteService;
  dailyTasks: DailyTaskService;
  dailyCreature: DailyCreatureService;
  idleTraining: IdleTrainingService;
  stamina: StaminaService;
  vip: VipService;
  gemShop: GemShopService;
  bestiary: BestiaryService;
  gemExchange: GemExchangeService;
  potions: PotionService;
  dailyBoss: DailyBossService;
  forge: ForgeService;
  enchantments: EnchantmentService;
  wear: WearService;
  outfits: OutfitService;
  loyalty: LoyaltyService;
  feedback: FeedbackService;
  /** The bag and gear the game plays with, kept in home_inventoryitem and home_equipmentitem. */
  playerItems: PlayerItemsService;
  loot: LootService;
  vocations: VocationRepository;
  world: WorldService;
  market: MarketService;
  ranking: RankingService;
  duels: DuelService;
  content: ContentService;
  guilds: GuildService;
  raidRewards: RaidRewardService;
  skills: SkillService;
  lootFilter: LootFilterService;
  quests: QuestService;
  friends: FriendService;
  updates: UpdateService;
}

/** What the services need besides their repositories. */
interface ServiceSetup {
  uow: UnitOfWork;
  hasher: PasswordHasher;
  mailer: Mailer;
  payments: PaymentGateway;
  /** Clock, log and luck: the real ones unless a test brings its own. */
  now?: () => number;
  log?: Log;
  rolls?: { loot?: Roll; chest?: Roll; roulette?: Roll; duel?: Roll; forge?: () => number };
}

/**
 * Ties the services to each other. The one place that does it: the server
 * gives it the repositories of PostgreSQL and the tests the ones in memory.
 */
export function createServices(repos: Repositories, { uow, hasher, mailer, payments, now, log, rolls = {} }: ServiceSetup): AppServices {
  const players = new PlayerService(repos.players, uow);
  const world = new WorldService(repos.world);
  const content = new ContentService(repos.content, now);
  const auth = new AuthService(repos.users, hasher, uow, now);
  const sessions = new SessionGuard(repos.users, now);

  // What a character owns.
  const playerItems = new PlayerItemsService(repos.items, players, content, repos.wear, rolls.loot);
  const gems = new GemService(repos.gems, players);
  const gold = new GoldService(repos.gold, players, content, playerItems, uow, now);
  const enchantments = new EnchantmentService(repos.enchantments, players, gold, playerItems, uow, now);
  const wear = new WearService(repos.wear, players, content, playerItems, gold, enchantments, uow);
  const forge = new ForgeService(repos.forge, players, gold, repos.dust, content, playerItems, uow, rolls.forge);
  const vip = new VipService(repos.vip, players, gems, uow, now);
  const stamina = new StaminaService(repos.stamina, players, vip, uow, now);
  const skills = new SkillService(repos.skills, players, uow);
  const lootFilter = new LootFilterService(repos.lootFilter, players, content, playerItems, gold, uow);

  // What it hunts and what the day brings.
  const loot = new LootService(content, repos.lootTables, rolls.loot);
  const stageCatalog = new StageCatalog(repos.stages, loot, now);
  const stageAccess = new StageAccess(repos.stages, stageCatalog, players);
  const loyalty = new LoyaltyService(repos.loyalty, players, now);
  const dailyTasks = new DailyTaskService(repos.dailyTasks, players, gems, uow, now);
  const dailyCreature = new DailyCreatureService(repos.dailyCreatures, repos.lootTables, now);
  const dailyBoss = new DailyBossService(stageCatalog, players, gold, now);
  const bestiary = new BestiaryService(repos.bestiary, repos.lootTables, players, gold, uow, now);
  const hunt = { catalog: stageCatalog, access: stageAccess, players, stamina, gold, lootFilter, skills, loot, wear, uow, now };

  return {
    auth,
    sessions,
    signUp: new SignUpService(auth, players, repos.vocations, world),
    remembered: new RememberedLoginService(repos.remembered, auth, now),
    resets: new PasswordResetService(repos.users, repos.resetCodes, hasher, mailer, uow, now, log),
    bans: new BanService(repos.bans, sessions, now, log),
    players,
    gameState: new GameStateService(repos.gameStates, players),
    stages: new StageService({ ...hunt, stages: repos.stages, offline: repos.offline, gems, dailyTasks, dailyCreature, dailyBoss, loyalty, vip, bestiary, log }),
    stageCatalog,
    stageAccess,
    gems,
    gold,
    bank: new BankService(repos.bank, players, gold, uow, now),
    chests: new ChestService(players, content, playerItems, gold, repos.dust, uow, rolls.chest),
    roulette: new RouletteService(players, playerItems, gold, gems, repos.dust, uow, now, rolls.roulette),
    dailyTasks,
    dailyCreature,
    idleTraining: new IdleTrainingService({ ...hunt, sessions: repos.offline, runs: repos.stages }),
    stamina,
    vip,
    gemShop: new GemShopService(repos.gemOrders, payments, repos.users, players, gems, uow, now, log),
    bestiary,
    gemExchange: new GemExchangeService(repos.gemOffers, players, gems, gold, uow),
    potions: new PotionService(players, playerItems, stamina, uow),
    dailyBoss,
    enchantments,
    wear,
    forge,
    loyalty,
    feedback: new FeedbackService(repos.feedback, players, now),
    outfits: new OutfitService(repos.outfits, players, gems, uow),
    duels: new DuelService(repos.duels, players, playerItems, content, gold, forge, enchantments, uow, now, rolls.duel),
    playerItems,
    loot,
    vocations: repos.vocations,
    world,
    market: new MarketService(repos.market, players, gems, gold, playerItems, content, vip, uow, now),
    ranking: new RankingService(repos.ranking, players, now),
    content,
    guilds: new GuildService(repos.guilds, players, gems, uow),
    raidRewards: new RaidRewardService(players, gold, gems, wear, uow),
    skills,
    lootFilter,
    quests: new QuestService({ quests: repos.quests, bestiary: repos.bestiary, stages: repos.stages, players, gold, skills, items: playerItems, uow, now }),
    friends: new FriendService(repos.friends, players, uow, now),
    updates: new UpdateService(repos.updates, now),
  };
}
