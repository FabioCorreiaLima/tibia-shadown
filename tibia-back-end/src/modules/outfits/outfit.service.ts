import { AppError } from "../../shared/errors.js";
import type { GemService } from "../gems/gem.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { OutfitRepository } from "./outfit.repository.js";

/** The outfit everyone owns; wearing it saves "" in home_player.outfit_name. */
export const DEFAULT_OUTFIT = "aventureiro";

/**
 * Outfits (trajes) from the traveler Caio. They only change how the character
 * looks, in town and in the stages: no bonus. Each one is bought once with
 * gems and can be worn again at any time for free.
 */
export class OutfitService {
  /** Called when a character changes outfit, so players online see it. */
  onChange: (playerId: number, outfit: string) => void = () => {};

  constructor(
    private readonly outfits: OutfitRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.view(playerId);
  }

  /** Buys the outfit with gems (once) and puts it on. */
  async buy(accountId: number, playerId: number, key: string) {
    await this.players.getOwned(accountId, playerId);
    const outfit = await this.find(key);
    const owned = await this.outfits.owned(playerId);
    if (key === DEFAULT_OUTFIT || owned.includes(key)) throw new AppError("You already have this outfit", 409, "OUTFIT_OWNED");
    if (outfit.priceGems > 0) await this.gems.spendOutfit(playerId, outfit.priceGems, `outfit:${key}`);
    await this.outfits.grant(playerId, key);
    await this.putOn(playerId, key);
    return this.view(playerId);
  }

  /** Puts on an outfit the character owns. */
  async wear(accountId: number, playerId: number, key: string) {
    await this.players.getOwned(accountId, playerId);
    const outfit = await this.find(key);
    const owned = await this.outfits.owned(playerId);
    if (key !== DEFAULT_OUTFIT && outfit.priceGems > 0 && !owned.includes(key)) {
      throw new AppError("Buy this outfit first", 422, "OUTFIT_NOT_OWNED");
    }
    await this.putOn(playerId, key);
    return this.view(playerId);
  }

  private async putOn(playerId: number, key: string) {
    const saved = key === DEFAULT_OUTFIT ? "" : key;
    await this.outfits.wear(playerId, saved);
    this.onChange(playerId, saved);
  }

  private async find(key: string) {
    const outfit = (await this.outfits.catalog()).find((o) => o.key === key);
    if (!outfit) throw new AppError("Unknown outfit", 404, "OUTFIT_NOT_FOUND");
    return outfit;
  }

  private async view(playerId: number) {
    const [catalog, owned, worn, wallet] = await Promise.all([
      this.outfits.catalog(), this.outfits.owned(playerId), this.outfits.worn(playerId), this.gems.balanceOf(playerId),
    ]);
    const known = new Set(catalog.map((o) => o.key));
    return {
      catalog,
      owned: [DEFAULT_OUTFIT, ...owned.filter((k) => k !== DEFAULT_OUTFIT && known.has(k))],
      worn: worn && known.has(worn) ? worn : DEFAULT_OUTFIT,
      gems: wallet,
    };
  }
}
