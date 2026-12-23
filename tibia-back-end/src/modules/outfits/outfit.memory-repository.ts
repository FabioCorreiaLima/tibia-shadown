import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { Player } from "../players/player.types.js";
import type { Outfit, OutfitRepository } from "./outfit.repository.js";

/** The catalog of migrations 022 and 044, for tests. */
export const DEFAULT_OUTFITS: Outfit[] = [
  { key: "aventureiro", title: "Traje de aventureiro", priceGems: 0, tint: "#ffffff", strength: 0, vocation: null },
  { key: "cinzas", title: "Traje das cinzas", priceGems: 15, tint: "#c4c4cc", strength: 0.85, vocation: null },
  { key: "rubi", title: "Traje rubi", priceGems: 25, tint: "#ff5a5a", strength: 0.8, vocation: null },
  { key: "esmeralda", title: "Traje esmeralda", priceGems: 25, tint: "#5af07f", strength: 0.8, vocation: null },
  { key: "safira", title: "Traje safira", priceGems: 25, tint: "#668cff", strength: 0.8, vocation: null },
  { key: "sol_poente", title: "Traje do sol poente", priceGems: 40, tint: "#ffa640", strength: 0.85, vocation: null },
  { key: "noite_profunda", title: "Traje da noite profunda", priceGems: 40, tint: "#7a5ac8", strength: 0.85, vocation: null },
  { key: "ouro_real", title: "Traje de ouro real", priceGems: 60, tint: "#ffd95a", strength: 0.9, vocation: null },
  { key: "cavaleiro_sombrio", title: "Cavaleiro das Sombras", priceGems: 80, tint: "#ffffff", strength: 0, vocation: "knight" },
  { key: "arqueiro_encapuzado", title: "Arqueiro Encapuzado", priceGems: 60, tint: "#ffffff", strength: 0, vocation: "paladin" },
  { key: "arqueiro_celeste", title: "Arqueiro Celeste", priceGems: 80, tint: "#ffffff", strength: 0, vocation: "paladin" },
  { key: "arqueiro_espectral", title: "Arqueiro Espectral", priceGems: 80, tint: "#ffffff", strength: 0, vocation: "paladin" },
];

export class InMemoryOutfitRepository implements OutfitRepository, Snapshottable {
  private readonly owns = new Map<number, Set<string>>();

  /** `players` is the player list of the in-memory player repository, so the outfit worn shows on the character. */
  constructor(private readonly players: Player[], private readonly outfits: Outfit[] = DEFAULT_OUTFITS) {}

  snapshot() {
    return snapshotOf(this.owns);
  }

  async catalog() {
    return this.outfits;
  }

  async owned(playerId: number) {
    return [...(this.owns.get(playerId) ?? [])].sort();
  }

  async grant(playerId: number, key: string) {
    const set = this.owns.get(playerId) ?? new Set<string>();
    this.owns.set(playerId, set);
    if (set.has(key)) return false;
    set.add(key);
    return true;
  }

  async wear(playerId: number, key: string) {
    const player = this.players.find((p) => p.id === playerId);
    if (player) player.outfitName = key;
  }

  async worn(playerId: number) {
    return this.players.find((p) => p.id === playerId)?.outfitName ?? "";
  }
}
