import { ENCHANTMENT_RULES, type EnchantmentKind } from "../enchantments/enchantment-rules.js";
import { forgedValue } from "../forge/forge-rules.js";
import type { ItemCatalog, PlayerItems } from "../inventory/bag.js";
import { usesAmmo } from "../inventory/worn-gear.js";
import { protectionOf, skillOf, weaponElement } from "../inventory/gear-effects.js";
import type { Player } from "../players/player.types.js";
import { skillPercent } from "../skills/skill-rules.js";
import type { DuelStats } from "./duel-rules.js";

/** Everything that makes a character stronger or weaker in a duel. */
interface Fighter {
  player: Player;
  catalog: ItemCatalog;
  gear: Pick<PlayerItems, "equipment" | "wornQuality">;
  /** The worn items with no uses left: they count for nothing. */
  broken: Set<string>;
  forged: { itemKey: string; tier: number }[];
  enchantments: { kind: string; itemKey: string }[];
}

interface Strength { attack: number; defense: number; health: number }

/** The numbers a character fights a duel with. */
export function fighterStats(fighter: Fighter): DuelStats {
  const { player, catalog, gear, broken } = fighter;
  const base: Strength = {
    attack: 10 + player.level * 2,
    defense: 5 + player.level,
    // Every character is created with the same maximum, so the level has to count here as it does in attack and defense.
    health: Math.max(player.healthMax, 150 + (player.level - 1) * 10),
  };
  const armed = withGear(base, fighter);
  const { attack, defense, health } = withTraining(withEnchantments(armed, fighter), player);
  const working = Object.fromEntries(Object.entries(gear.equipment).filter(([, key]) => !broken.has(key)));
  return {
    playerId: player.id, name: player.name, level: player.level,
    vocation: (player.vocationName ?? "").toLowerCase(), health, attack, defense,
    element: weaponElement(working, catalog), protects: protectionOf(working, catalog),
  };
}

function withGear({ attack, defense, health }: Strength, { catalog, gear, broken, forged }: Fighter): Strength {
  const tiers = new Map(forged.map((f) => [f.itemKey, f.tier]));
  for (const [slot, key] of Object.entries(gear.equipment)) {
    const item = catalog[key];
    if (!item || slot === "ammo" || broken.has(key)) continue;
    const tier = tiers.get(key);
    const quality = gear.wornQuality?.[slot];
    // The arrow makes the blow of a bow, so it grows with the forge of the bow.
    const shot = slot === "weapon" && usesAmmo(key) ? catalog[gear.equipment.ammo ?? ""]?.attack ?? 0 : 0;
    attack += forgedValue((item.attack ?? 0) + shot, tier) + (quality?.attack ?? 0) + skillOf(item);
    defense += forgedValue(item.defense ?? 0, tier) + forgedValue(item.armor ?? 0, tier) + (quality?.defense ?? 0);
    if (slot === "weapon") attack += averageOf(item.damage);
  }
  return { attack, defense, health };
}

function withEnchantments({ attack, defense, health }: Strength, { gear, broken, enchantments }: Fighter): Strength {
  let damagePercent = 0;
  for (const e of enchantments) {
    const rule = ENCHANTMENT_RULES.kinds[e.kind as EnchantmentKind] as Record<string, unknown> | undefined;
    if (!rule || gear.equipment[String(rule.slot)] !== e.itemKey || broken.has(e.itemKey)) continue;
    damagePercent += Number(rule.damagePercent ?? 0);
    defense += Number(rule.defense ?? 0);
    health += Number(rule.maxHealth ?? 0);
  }
  return { attack: Math.round(attack * (1 + damagePercent / 100)), defense, health };
}

/** The training points spent count here as they do in the stages. */
function withTraining({ attack, defense, health }: Strength, player: Player): Strength {
  const more = (amount: number, percent: number) => Math.round(amount * (1 + percent / 100));
  return {
    attack: more(attack, skillPercent("attack", player.skillAttack)), defense: more(defense, skillPercent("defense", player.skillDefense)), health,
  };
}

/** 15 for a weapon with a damage of "10-20". */
function averageOf(text: string | undefined): number {
  const numbers = (text ?? "").match(/\d+/g)?.map(Number) ?? [];
  return numbers.length === 0 ? 0 : Math.round(numbers.reduce((s, n) => s + n, 0) / numbers.length);
}
