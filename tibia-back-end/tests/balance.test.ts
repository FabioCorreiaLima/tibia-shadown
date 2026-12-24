import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import type { ContentItem } from "../src/modules/content/content.repository.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { blockedBy, simulateDuel, type DuelStats } from "../src/modules/duels/duel.service.js";
import { usesAmmo } from "../src/modules/inventory/bag.js";
import { protectionOf, skillOf, weaponElement } from "../src/modules/inventory/gear-effects.js";
import { buildTestApp } from "./helpers.js";

const { items } = JSON.parse(readFileSync(new URL("../../items/data/items.json", import.meta.url), "utf8")) as { items: Record<string, ContentItem> };
const VOCATIONS = ["knight", "paladin", "sorcerer", "druid"];
const SLOTS = ["weapon", "shield", "head", "body", "legs", "boots", "amulet", "ring", "trinket"];

/** The strongest a character of this level gets from the items alone. */
function best(vocation: string, level: number): DuelStats {
  const wearable = Object.entries(items).filter(([, i]) => (i.level || 1) <= level && (!i.vocations?.length || i.vocations.includes(vocation)));
  const arrow = Math.max(0, ...wearable.filter(([, i]) => i.slot === "ammo").map(([, i]) => i.attack ?? 0));
  const stats: DuelStats = { playerId: 1, name: vocation, level, vocation, health: 150 + (level - 1) * 10, attack: 10 + level * 2, defense: 5 + level, element: "physical", protects: {} };
  const worn: Record<string, string> = {};
  if (arrow) worn.ammo = wearable.find(([, i]) => i.slot === "ammo" && i.attack === arrow)![0];
  for (const slot of SLOTS) {
    const pieces = wearable.filter(([, i]) => i.slot === slot).map(([id, i]) => ({ id,
      attack: (i.attack ?? 0) + (usesAmmo(id) ? arrow : 0), defense: (i.defense ?? 0) + (i.armor ?? 0),
    }));
    const by = slot === "weapon" ? "attack" as const : "defense" as const;
    const piece = pieces.sort((a, b) => b[by] - a[by])[0];
    stats.attack += piece?.attack ?? 0;
    stats.defense += piece?.defense ?? 0;
    if (!piece) continue;
    stats.attack += skillOf(items[piece.id]!);
    worn[slot] = piece.id;
  }
  stats.element = weaponElement(worn, items);
  stats.protects = protectionOf(worn, items);
  return stats;
}

/** The same dice every time, so the test never depends on luck. */
function dice(seed: number) {
  return (max: number) => {
    seed = (Math.imul(seed, 1_103_515_245) + 12_345) >>> 0;
    return Math.floor((seed / 2 ** 32) * max);
  };
}

/** Out of the duels against the other three vocations, the share this one wins. */
function winRate(vocation: string, level: number): number {
  const roll = dice(level);
  const me = best(vocation, level);
  let won = 0;
  let fought = 0;
  for (const other of VOCATIONS.filter((v) => v !== vocation)) {
    const rival = best(other, level);
    for (let i = 0; i < 200; i++) {
      won += simulateDuel(me, rival, roll).winner === 1 ? 1 : 0;
      won += simulateDuel(rival, me, roll).winner === 2 ? 1 : 0;
      fought += 2;
    }
  }
  return won / fought;
}

describe("balance between the vocations", () => {
  it.each([150, 200, 300, 400])("no vocation rules the duels of level %i", (level) => {
    for (const vocation of VOCATIONS) {
      const rate = winRate(vocation, level);
      expect(rate, vocation).toBeGreaterThan(0.33);
      expect(rate, vocation).toBeLessThan(0.67);
    }
  });

  it.each([1, 5, 10, 15, 20, 25, 30, 34, 50, 70])("sorcerers and druids have a chance at level %i", (level) => {
    for (const vocation of ["sorcerer", "druid"]) expect(winRate(vocation, level), vocation).toBeGreaterThan(0.33);
  });

  it("lets spells go through more armor than blades", () => {
    const rival = best("knight", 100);
    expect(blockedBy(best("sorcerer", 100), rival)).toBeLessThan(blockedBy(best("knight", 100), rival));
  });

  it("counts the arrow in the attack of a bow, and only of a bow", async () => {
    const { app, duels, playerItems } = await buildTestApp({
      content: new InMemoryContentRepository({ version: 1, items: Object.entries(items), merchants: [] }),
    });
    const reg = await app.inject({ method: "POST", url: "/auth/register", payload: { email: "bow@example.com", password: "senha123", name: "Arqueiro" } });
    const headers = { authorization: `Bearer ${reg.json().token as string}` };
    const created = await app.inject({ method: "POST", url: "/players", headers, payload: { name: "Arqueiro", vocationId: 3 } });
    const id = created.json().id as number;
    const at = async (item: string) => (await playerItems.load(id)).bag.findIndex((s) => s.id === item);
    const wear = async (item: string) => {
      const reply = await app.inject({ method: "POST", url: `/players/${id}/items/equip`, headers, payload: { index: await at(item), item } });
      expect(reply.statusCode, reply.body).toBe(200);
      return (await duels.statsOf(id)).attack;
    };
    const sword = (await duels.statsOf(id)).attack;
    expect(await wear("flecha_basica")).toBe(sword);
    const base = sword - (items.espada_basica!.attack ?? 0);
    expect(await wear("arco_basico")).toBe(base + (items.arco_basico!.attack ?? 0) + items.flecha_basica!.attack!);
    await app.close();
  });
});
