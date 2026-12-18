import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { toContentSpell, toContentTalent, toContentVocation } from "../src/modules/content/content.pg-repository.js";
import { TALENT_NODES } from "../src/modules/game-state/talent-tree.js";
import { buildTestApp } from "./helpers.js";

const sword = { name: "Espada", type: "weapon", slot: "weapon", rarity: "common", level: 1, vocations: ["knight"], price: 10, sell: 3, desc: "Uma espada.", attack: 5 };
const potion = { name: "Poção", type: "potion", slot: "", rarity: "common", level: 1, vocations: [], price: 5, sell: 1, desc: "Cura.", effect: "heal", stack: 100 };

describe("content", () => {
  it("returns the version without signing in", async () => {
    const { app } = await buildTestApp({ content: new InMemoryContentRepository({ version: 3, items: [], merchants: [] }) });
    const res = await app.inject({ method: "GET", url: "/content/version" });
    expect(res.statusCode).toBe(200);
    expect(res.json()).toEqual({ version: 3 });
    await app.close();
  });

  it("returns items in order and the merchants", async () => {
    const repo = new InMemoryContentRepository({
      version: 2,
      items: [["sword", sword], ["potion", potion]],
      merchants: [["smith", { name: "Ferreiro", items: ["sword"] }]],
    });
    const { app } = await buildTestApp({ content: repo });
    const res = await app.inject({ method: "GET", url: "/content" });
    expect(res.statusCode).toBe(200);
    const body = res.json();
    expect(body.version).toBe(2);
    expect(Object.keys(body.items)).toEqual(["sword", "potion"]);
    expect(body.items.potion).toEqual(potion);
    expect(body.merchants).toEqual({ smith: { name: "Ferreiro", items: ["sword"] } });
    await app.close();
  });

  it("sends vocations with their spells in order, and the talent tree", async () => {
    const strike = { spell_name: "exori", display_name: "Exori", vocation: "knight", mana_cost: 20, cooldown: 1, damage: 10, heal_amount: 0, level_required: 1, cast_type: "area", element: "physical", duration: 0.2, area_radius: 40, projectile_speed: 300, damage_buff_multiplier: 1, defense_buff: 0, speed_buff_multiplier: 1, taunt_targets: false, support_target_group: "player", unlocked_by_default: true, orbit: false, icon: "exori" };
    const heal = { ...strike, spell_name: "exura", display_name: "Exura", cast_type: "buff", icon: "exura" };
    const bolt = { ...strike, spell_name: "exevo", display_name: "Exevo", vocation: "sorcerer", icon: "exevo" };
    const knight = { name: "Knight", description: "Combate.", max_health: 140, max_mana: 50, mana_regeneration: 1, movement_speed: 75, defense: 5 };
    const sorcerer = { ...knight, name: "Sorcerer", max_health: 80 };
    const node = { id: "vigor", title: "Vigor", desc: "+20 de vida máxima.", col: 2, row: 0, parent: "", level: 1, cost: 1, branch: "root", bonus: { max_health: 20 } };
    const repo = new InMemoryContentRepository({
      version: 4, items: [], merchants: [],
      vocations: [["knight", knight], ["sorcerer", sorcerer]],
      spells: [["exori", strike], ["exevo", bolt], ["exura", heal]],
      talentTree: { columns: 6, rows: 4, points_per_levels: 3 },
      talents: [node],
    });
    const { app } = await buildTestApp({ content: repo });
    const body = (await app.inject({ method: "GET", url: "/content" })).json();
    expect(Object.keys(body.vocations)).toEqual(["knight", "sorcerer"]);
    expect(body.vocations.knight.spells).toEqual(["exori", "exura"]);
    expect(body.vocations.sorcerer.spells).toEqual(["exevo"]);
    expect(Object.keys(body.spells)).toEqual(["exori", "exevo", "exura"]);
    expect(body.talents).toEqual({ columns: 6, rows: 4, points_per_levels: 3, nodes: [node] });
    await app.close();
  });

  it("leaves the new sections empty when the database has none yet", async () => {
    const { app } = await buildTestApp({ content: new InMemoryContentRepository({ version: 1, items: [], merchants: [] }) });
    const body = (await app.inject({ method: "GET", url: "/content" })).json();
    expect(body.vocations).toEqual({});
    expect(body.spells).toEqual({});
    expect(body.talents).toEqual({ columns: 5, rows: 5, points_per_levels: 2, nodes: [] });
    await app.close();
  });
});

// What migration 009 puts in the database must read back as the game's own files
// (tests/fixtures/phase3_content.json comes from the vocation and spell files).
describe("content mappers", () => {
  const fixture = JSON.parse(readFileSync(new URL("../../tests/fixtures/phase3_content.json", import.meta.url), "utf8"));

  it("turns a home_vocation row into the vocation the game reads", () => {
    const knight = fixture.vocations.knight;
    const { spells: _spells, ...stats } = knight;
    // name is the key ("knight"), description the site's title ("Knight"), selection_text the game's text.
    const row = {
      game_key: "knight", title: knight.name, selection_text: knight.description, start_health: knight.max_health,
      start_mana: knight.max_mana, mana_regeneration: knight.mana_regeneration, movement_speed: knight.movement_speed,
      defense: knight.defense,
    };
    expect(toContentVocation(row)).toEqual(stats);
    expect(toContentVocation({ ...row, selection_text: null }).description).toBe("");
  });

  it("turns a home_spells row into the spell the game reads", () => {
    const spell = fixture.spells.exori_ico;
    // As migration 009 stores it: cast type in "group", element in effect, healing in
    // heal_min, and the rest in effect_data.
    const row = {
      game_key: "exori_ico", name: spell.display_name, spell_words: spell.spell_name, vocation_key: spell.vocation,
      mana: spell.mana_cost, level: spell.level_required, heal_min: spell.heal_amount, cast_type: spell.cast_type,
      element: spell.element, cooldown: spell.cooldown, damage: spell.damage,
      effect_data: {
        order: 3, duration: spell.duration, area_radius: spell.area_radius, projectile_speed: spell.projectile_speed,
        damage_buff_multiplier: spell.damage_buff_multiplier, defense_buff: spell.defense_buff,
        speed_buff_multiplier: spell.speed_buff_multiplier, taunt_targets: spell.taunt_targets,
        support_target_group: spell.support_target_group, unlocked_by_default: spell.unlocked_by_default,
        orbit: spell.orbit, icon: spell.icon,
      },
    };
    expect(toContentSpell(row)).toEqual(spell);
  });

  it("turns a home_talent_node row into the node the game reads, empty parent included", () => {
    const first = fixture.talents.nodes[0];
    const row = { game_key: first.id, title: first.title, description: first.desc, col: first.col, row: first.row, parent_key: null, level: first.level, cost: first.cost, branch: first.branch, bonus: first.bonus };
    expect(toContentTalent(row)).toEqual(first);
  });

  it("keeps the talent tree in the content equal to the one the server checks on save", () => {
    const nodes: Array<{ id: string; parent: string; level: number; cost: number }> = fixture.talents.nodes;
    expect(nodes.map(({ id, parent, level, cost }) => ({ id, parent, level, cost }))).toEqual(TALENT_NODES);
    expect(fixture.talents.points_per_levels).toBe(2);
    expect([fixture.talents.columns, fixture.talents.rows]).toEqual([5, 5]);
  });
});
