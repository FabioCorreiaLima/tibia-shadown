import type { ContentItem } from "../content/content.repository.js";
import { usesAmmo } from "./bag.js";

/** What the worn gear does besides its numbers; the game counts it the same way (PlayerInventory). */

/** The most the gear takes off, or adds to, the damage of one element. */
export const MAX_PROTECTION = 0.3;

type Worn = Record<string, string>;
type Catalog = Record<string, ContentItem>;

/** The skill points of a piece: 3 for "+3 habilidade, +10 velocidade". Each one is a point of attack in a duel. */
export function skillOf(item: ContentItem): number {
  return Number(/\+(\d+) habilidade/.exec(item.bonus ?? "")?.[1] ?? 0);
}

/** The element of the basic attack: the weapon's, or the arrow's in a bow. */
export function weaponElement(worn: Worn, catalog: Catalog): string {
  const key = worn.weapon && usesAmmo(worn.weapon) ? worn.ammo : worn.weapon;
  return catalog[key ?? ""]?.element ?? "physical";
}

/** Share of each element's damage that the worn pieces take off together: { fire: 0.12 }. */
export function protectionOf(worn: Worn, catalog: Catalog): Record<string, number> {
  const percent: Record<string, number> = {};
  for (const key of Object.values(worn)) {
    for (const [element, value] of Object.entries(catalog[key]?.protects ?? {})) percent[element] = (percent[element] ?? 0) + value;
  }
  return Object.fromEntries(Object.entries(percent)
    .map(([element, value]) => [element, Math.max(-MAX_PROTECTION, Math.min(MAX_PROTECTION, value / 100))]));
}
