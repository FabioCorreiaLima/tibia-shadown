import { describe, expect, it } from "vitest";
import { buildTestApp } from "./helpers.js";

/** Each part of the town's answer and the address that gives only it. */
const PARTS = {
  danger: "/stages/danger", boss: "/daily-boss", forge: "/forge", wear: "/wear", enchantments: "/enchantments", items: "/items",
  outfits: "/outfits", gems: "/gems", gold: "/gold", training: "/training", stamina: "/stamina", vip: "/vip", bestiary: "/bestiary",
  skills: "/skills", lootFilter: "/loot-filter",
};

async function hero(t: Awaited<ReturnType<typeof buildTestApp>>, name: string) {
  const { token, player } = (await t.app.inject({ method: "POST", url: "/auth/register", payload: {
    email: `${name}@example.com`, password: "senha123", character: { name, vocation: "Knight" } } })).json();
  const get = async (url: string) => t.app.inject({ method: "GET", url, headers: { authorization: `Bearer ${token}` } });
  return { id: player.id as number, get };
}

describe("entering the town", () => {
  it("answers in one go the same as each address by itself", async () => {
    const now = Date.UTC(2026, 11, 24, 15, 0, 0);
    const t = await buildTestApp({ clock: () => now, dailyBoss: true });
    const ana = await hero(t, "Ana");
    const town = await ana.get(`/players/${ana.id}/town`);
    expect(town.statusCode).toBe(200);
    const { creature, events, friends, ...parts } = town.json();
    expect(Object.keys(parts).sort()).toEqual(Object.keys(PARTS).sort());
    for (const [part, path] of Object.entries(PARTS)) {
      expect(parts[part], part).toEqual((await ana.get(`/players/${ana.id}${path}`)).json());
    }
    expect(friends).toEqual({ waiting: 0 });
    expect(creature).toEqual((await ana.get("/daily-creature")).json());
    expect(events).toEqual((await ana.get("/events")).json());
    // The very first read already shows the welcome gems everywhere.
    expect([parts.gems.gems, parts.outfits.gems]).toEqual([30, 30]);
  });

  it("is only for the owner of the character", async () => {
    const t = await buildTestApp();
    const ana = await hero(t, "Ana");
    const bia = await hero(t, "Bia");
    expect((await bia.get(`/players/${ana.id}/town`)).statusCode).toBe(403);
    expect((await t.app.inject({ method: "GET", url: `/players/${ana.id}/town` })).statusCode).toBe(401);
  });
});
