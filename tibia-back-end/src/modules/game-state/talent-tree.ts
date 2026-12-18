/**
 * Talent tree rules the server checks when a game is saved.
 * Copied from data/talents/talent_tree.json in the game; a test keeps the two equal.
 */
export interface TalentNode {
  id: string;
  parent: string;
  level: number;
  cost: number;
}

export const POINTS_PER_LEVELS = 2;

export const TALENT_NODES: readonly TalentNode[] = [
  { id: "vigor", parent: "", level: 1, cost: 1 },
  { id: "weapon_mastery", parent: "vigor", level: 3, cost: 1 },
  { id: "critical_strike", parent: "weapon_mastery", level: 5, cost: 2 },
  { id: "movement_training", parent: "weapon_mastery", level: 5, cost: 2 },
  { id: "berserker", parent: "critical_strike", level: 7, cost: 2 },
  { id: "battle_rhythm", parent: "movement_training", level: 7, cost: 2 },
  { id: "mana_affinity", parent: "vigor", level: 3, cost: 1 },
  { id: "spell_reach", parent: "mana_affinity", level: 5, cost: 2 },
  { id: "quick_cast", parent: "spell_reach", level: 7, cost: 2 },
  { id: "spell_slot", parent: "spell_reach", level: 9, cost: 3 },
  { id: "tough_skin", parent: "vigor", level: 3, cost: 1 },
  { id: "second_wind", parent: "tough_skin", level: 5, cost: 2 },
  { id: "hardy", parent: "tough_skin", level: 5, cost: 2 },
  { id: "bulwark", parent: "hardy", level: 7, cost: 2 },
  { id: "vocation_master", parent: "quick_cast", level: 10, cost: 3 },
  { id: "hunter_instinct", parent: "vigor", level: 3, cost: 1 },
  { id: "regeneration", parent: "vigor", level: 3, cost: 1 },
];

const BY_ID = new Map(TALENT_NODES.map((n) => [n.id, n]));

export function talentPointsForLevel(level: number): number {
  return Math.max(0, Math.floor((Math.max(1, Math.floor(level)) - 1) / POINTS_PER_LEVELS));
}

/**
 * Keeps only talents that exist, have their parent, meet their level and fit
 * the points the level gives, in the order they were taken. Same rule as the
 * game's TalentTree.sanitize, so old or edited saves are cleaned, not refused.
 */
export function sanitizeTalents(spent: unknown, level: number): string[] {
  if (!Array.isArray(spent)) return [];
  const budget = talentPointsForLevel(level);
  const pending: string[] = [];
  for (const id of spent) {
    if (typeof id === "string" && !pending.includes(id)) pending.push(id);
  }
  const out: string[] = [];
  let used = 0;
  let changed = true;
  while (changed) {
    changed = false;
    for (const id of [...pending]) {
      const node = BY_ID.get(id);
      if (!node) {
        pending.splice(pending.indexOf(id), 1);
        continue;
      }
      if (node.parent && !out.includes(node.parent)) continue;
      if (level < node.level) continue;
      if (used + node.cost > budget) continue;
      out.push(id);
      used += node.cost;
      pending.splice(pending.indexOf(id), 1);
      changed = true;
    }
  }
  return out;
}
