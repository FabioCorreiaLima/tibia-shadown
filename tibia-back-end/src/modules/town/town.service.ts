import type { AppServices } from "../../container.js";
import { eventsView } from "../events/timed-events.js";

type TownServices = Pick<AppServices,
  "players" | "stageAccess" | "dailyCreature" | "dailyBoss" | "forge" | "wear" | "enchantments" | "playerItems" | "outfits" | "gems" | "gold" | "idleTraining" | "stamina" | "vip" | "bestiary" | "skills" | "lootFilter" | "friends">;

/**
 * Everything the town shows as the character enters it, in one answer: each
 * part is what its own address answers. The login and the owner are checked
 * once, and the parts are read at the same time.
 */
export class TownService {
  constructor(private readonly s: TownServices, private readonly now: () => number = Date.now) {}

  async view(accountId: number, playerId: number) {
    const { s } = this;
    const player = await s.players.getOwned(accountId, playerId);
    const [danger, creature, boss, forge, wear, enchantments, items, outfits, gems, gold, training, stamina, vip, bestiary, skills, lootFilter, friends] = await Promise.all([
      s.stageAccess.dangerLevelsOf(player), s.dailyCreature.today(), s.dailyBoss.todayOf(player), s.forge.statusOf(playerId), s.wear.statusOf(playerId),
      s.enchantments.statusOf(playerId), s.playerItems.viewOf(playerId), s.outfits.statusOf(player), s.gems.walletOf(playerId), s.gold.walletOf(playerId),
      s.idleTraining.statusOf(playerId), s.stamina.statusOf(playerId), s.vip.statusOf(playerId), s.bestiary.statusOf(playerId),
      s.skills.statusOf(player), s.lootFilter.statusOf(playerId), s.friends.waitingFor(playerId),
    ]);
    return { danger, creature, boss, events: eventsView(this.now()), forge, wear, enchantments, items, outfits, gems, gold, training, stamina, vip, bestiary, skills, lootFilter, friends };
  }
}
