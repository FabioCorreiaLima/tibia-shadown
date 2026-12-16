import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { cleanTalents } from "../src/modules/game-state/game-state.service.js";
import { POINTS_PER_LEVELS, TALENT_NODES, sanitizeTalents, talentPointsForLevel } from "../src/modules/game-state/talent-tree.js";

describe("talent tree", () => {
  it("matches the game's tree file", () => {
    const game = JSON.parse(readFileSync(new URL("../../data/talents/talent_tree.json", import.meta.url), "utf8"));
    expect(POINTS_PER_LEVELS).toBe(game.points_per_levels);
    expect(TALENT_NODES).toEqual(
      game.nodes.map((n: any) => ({ id: n.id, parent: n.parent, level: n.level, cost: n.cost })),
    );
  });

  it("has one root and every parent exists", () => {
    const ids = new Set(TALENT_NODES.map((n) => n.id));
    expect(TALENT_NODES.filter((n) => n.parent === "")).toHaveLength(1);
    for (const n of TALENT_NODES) if (n.parent) expect(ids.has(n.parent)).toBe(true);
  });

  it("gives a point every two levels", () => {
    expect(talentPointsForLevel(1)).toBe(0);
    expect(talentPointsForLevel(3)).toBe(1);
    expect(talentPointsForLevel(9)).toBe(4);
  });

  it("keeps valid talents and drops the rest", () => {
    expect(sanitizeTalents(["vigor", "weapon_mastery", "mana_affinity"], 9)).toEqual(["vigor", "weapon_mastery", "mana_affinity"]);
    // unknown id, missing parent, duplicates
    expect(sanitizeTalents(["vigor", "ghost", "quick_cast", "vigor"], 30)).toEqual(["vigor"]);
    // parent taken later in the list still counts
    expect(sanitizeTalents(["weapon_mastery", "vigor"], 9)).toEqual(["vigor", "weapon_mastery"]);
    // over the point budget
    expect(sanitizeTalents(["vigor", "weapon_mastery", "mana_affinity", "tough_skin"], 5)).toEqual(["vigor", "weapon_mastery"]);
    // below the level a talent asks for
    expect(sanitizeTalents(["vigor", "weapon_mastery", "critical_strike"], 4)).toEqual(["vigor"]);
    expect(sanitizeTalents("vigor", 9)).toEqual([]);
  });

  it("cleans every class in a saved game", () => {
    const state = { player: { classes: { knight: { level: 30, spent_talents: ["vigor", "berserker"] }, druid: { level: 2 } } } };
    expect(cleanTalents(state, 9)).toEqual({ player: { classes: { knight: { level: 30, spent_talents: ["vigor"] }, druid: { level: 2 } } } });
  });
});
