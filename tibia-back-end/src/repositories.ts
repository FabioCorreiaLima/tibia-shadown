import type { GemOrderRepository } from "./modules/gem-shop/gem-order.repository.js";
import { PgGemOrderRepository } from "./modules/gem-shop/gem-order.pg-repository.js";
import type { BestiaryRepository } from "./modules/bestiary/bestiary.repository.js";
import { PgBestiaryRepository } from "./modules/bestiary/bestiary.pg-repository.js";
import type { VipRepository } from "./modules/vip/vip.repository.js";
import { PgVipRepository } from "./modules/vip/vip.pg-repository.js";
import type { GemOfferRepository } from "./modules/gem-exchange/gem-offer.repository.js";
import { PgGemOfferRepository } from "./modules/gem-exchange/gem-offer.pg-repository.js";
import type { SkillRepository } from "./modules/skills/skill.repository.js";
import { PgSkillRepository } from "./modules/skills/skill.pg-repository.js";
import type { LootFilterRepository } from "./modules/loot-filter/loot-filter.repository.js";
import { PgLootFilterRepository } from "./modules/loot-filter/loot-filter.pg-repository.js";
import type { QuestRepository } from "./modules/quests/quest.repository.js";
import { PgQuestRepository } from "./modules/quests/quest.pg-repository.js";
import type { FriendRepository } from "./modules/friends/friend.repository.js";
import { PgFriendRepository } from "./modules/friends/friend.pg-repository.js";
import { PgUpdateRepository, type UpdateRepository } from "./modules/updates/update.repository.js";
import type { Db } from "./database/pool.js";
import { CachedLootTableRepository } from "./modules/inventory/loot-table.cached-repository.js";
import { PgUserRepository } from "./modules/auth/user.pg-repository.js";
import type { UserRepository } from "./modules/auth/user.repository.js";
import { PgPasswordResetRepository } from "./modules/auth/password-reset.pg-repository.js";
import type { PasswordResetRepository } from "./modules/auth/password-reset.repository.js";
import { PgRememberedLoginRepository } from "./modules/auth/remembered-login.pg-repository.js";
import type { RememberedLoginRepository } from "./modules/auth/remembered-login.repository.js";
import { PgBanRepository } from "./modules/bans/ban.pg-repository.js";
import type { BanRepository } from "./modules/bans/ban.repository.js";
import { PgPlayerRepository } from "./modules/players/player.pg-repository.js";
import type { PlayerRepository } from "./modules/players/player.repository.js";
import { PgGameStateRepository } from "./modules/game-state/game-state.pg-repository.js";
import type { GameStateRepository } from "./modules/game-state/game-state.repository.js";
import { PgPlayerItemsRepository } from "./modules/inventory/player-items.pg-repository.js";
import type { PlayerItemsRepository } from "./modules/inventory/player-items.repository.js";
import { PgLootTableRepository } from "./modules/inventory/loot-table.pg-repository.js";
import type { LootTableRepository } from "./modules/inventory/loot-table.repository.js";
import { PgVocationRepository, type VocationRepository } from "./modules/vocations/vocation.repository.js";
import { PgWorldRepository } from "./modules/world/world.pg-repository.js";
import type { WorldRepository } from "./modules/world/world.repository.js";
import { PgMarketRepository } from "./modules/market/market.pg-repository.js";
import type { MarketRepository } from "./modules/market/market.repository.js";
import { PgRankingRepository } from "./modules/ranking/ranking.pg-repository.js";
import type { RankingRepository } from "./modules/ranking/ranking.repository.js";
import { PgStageRepository } from "./modules/stages/stage.pg-repository.js";
import type { StageRepository } from "./modules/stages/stage.repository.js";
import { PgGemRepository } from "./modules/gems/gem.pg-repository.js";
import type { GemRepository } from "./modules/gems/gem.repository.js";
import { PgGoldRepository } from "./modules/gold/gold.pg-repository.js";
import type { GoldRepository } from "./modules/gold/gold.repository.js";
import { PgDailyTaskRepository } from "./modules/daily-tasks/daily-task.pg-repository.js";
import type { DailyTaskRepository } from "./modules/daily-tasks/daily-task.repository.js";
import { PgDailyCreatureRepository } from "./modules/daily-creature/daily-creature.pg-repository.js";
import type { DailyCreatureRepository } from "./modules/daily-creature/daily-creature.repository.js";
import { PgEnchantmentRepository } from "./modules/enchantments/enchantment.pg-repository.js";
import type { EnchantmentRepository } from "./modules/enchantments/enchantment.repository.js";
import { PgWearRepository } from "./modules/wear/wear.pg-repository.js";
import type { WearRepository } from "./modules/wear/wear.repository.js";
import { PgOutfitRepository } from "./modules/outfits/outfit.pg-repository.js";
import type { OutfitRepository } from "./modules/outfits/outfit.repository.js";
import { PgLoyaltyRepository } from "./modules/loyalty/loyalty.pg-repository.js";
import type { LoyaltyRepository } from "./modules/loyalty/loyalty.repository.js";
import { PgFeedbackRepository } from "./modules/feedback/feedback.pg-repository.js";
import type { FeedbackRepository } from "./modules/feedback/feedback.repository.js";
import { PgDustRepository } from "./modules/forge/dust.pg-repository.js";
import type { DustRepository } from "./modules/forge/dust.repository.js";
import { PgForgeRepository } from "./modules/forge/forge.pg-repository.js";
import type { ForgeRepository } from "./modules/forge/forge.repository.js";
import { PgDuelRepository } from "./modules/duels/duel.pg-repository.js";
import type { DuelRepository } from "./modules/duels/duel.repository.js";
import { PgIdleTrainingRepository } from "./modules/idle-training/idle-training.pg-repository.js";
import type { IdleTrainingRepository } from "./modules/idle-training/idle-training.repository.js";
import { PgStaminaRepository } from "./modules/stamina/stamina.pg-repository.js";
import type { StaminaRepository } from "./modules/stamina/stamina.repository.js";
import { PgBankRepository } from "./modules/bank/bank.pg-repository.js";
import type { BankRepository } from "./modules/bank/bank.repository.js";
import { PgContentRepository } from "./modules/content/content.pg-repository.js";
import type { ContentRepository } from "./modules/content/content.repository.js";
import { PgGuildRepository } from "./modules/guilds/guild.pg-repository.js";
import type { GuildRepository } from "./modules/guilds/guild.repository.js";

/** Everything the services keep, by what it holds. The real ones read PostgreSQL; the tests have theirs in memory. */
export interface Repositories {
  users: UserRepository;
  resetCodes: PasswordResetRepository;
  remembered: RememberedLoginRepository;
  bans: BanRepository;
  players: PlayerRepository;
  gameStates: GameStateRepository;
  items: PlayerItemsRepository;
  lootTables: LootTableRepository;
  vocations: VocationRepository;
  world: WorldRepository;
  market: MarketRepository;
  ranking: RankingRepository;
  stages: StageRepository;
  gems: GemRepository;
  gold: GoldRepository;
  dailyTasks: DailyTaskRepository;
  dailyCreatures: DailyCreatureRepository;
  enchantments: EnchantmentRepository;
  wear: WearRepository;
  outfits: OutfitRepository;
  loyalty: LoyaltyRepository;
  feedback: FeedbackRepository;
  dust: DustRepository;
  forge: ForgeRepository;
  duels: DuelRepository;
  offline: IdleTrainingRepository;
  stamina: StaminaRepository;
  bank: BankRepository;
  content: ContentRepository;
  guilds: GuildRepository;
  bestiary: BestiaryRepository;
  vip: VipRepository;
  gemOffers: GemOfferRepository;
  gemOrders: GemOrderRepository;
  skills: SkillRepository;
  lootFilter: LootFilterRepository;
  quests: QuestRepository;
  friends: FriendRepository;
  updates: UpdateRepository;
}

export function pgRepositories(db: Db): Repositories {
  return {
    users: new PgUserRepository(db),
    resetCodes: new PgPasswordResetRepository(db),
    remembered: new PgRememberedLoginRepository(db),
    bans: new PgBanRepository(db),
    players: new PgPlayerRepository(db),
    gameStates: new PgGameStateRepository(db),
    items: new PgPlayerItemsRepository(db),
    lootTables: new CachedLootTableRepository(new PgLootTableRepository(db)),
    vocations: new PgVocationRepository(db),
    world: new PgWorldRepository(db),
    market: new PgMarketRepository(db),
    ranking: new PgRankingRepository(db),
    stages: new PgStageRepository(db),
    gems: new PgGemRepository(db),
    gold: new PgGoldRepository(db),
    dailyTasks: new PgDailyTaskRepository(db),
    dailyCreatures: new PgDailyCreatureRepository(db),
    enchantments: new PgEnchantmentRepository(db),
    wear: new PgWearRepository(db),
    outfits: new PgOutfitRepository(db),
    loyalty: new PgLoyaltyRepository(db),
    feedback: new PgFeedbackRepository(db),
    dust: new PgDustRepository(db),
    forge: new PgForgeRepository(db),
    duels: new PgDuelRepository(db),
    offline: new PgIdleTrainingRepository(db),
    stamina: new PgStaminaRepository(db),
    bank: new PgBankRepository(db),
    content: new PgContentRepository(db),
    guilds: new PgGuildRepository(db),
    bestiary: new PgBestiaryRepository(db),
    vip: new PgVipRepository(db),
    gemOffers: new PgGemOfferRepository(db),
    gemOrders: new PgGemOrderRepository(db),
    skills: new PgSkillRepository(db),
    lootFilter: new PgLootFilterRepository(db),
    quests: new PgQuestRepository(db),
    friends: new PgFriendRepository(db),
    updates: new PgUpdateRepository(db),
  };
}
