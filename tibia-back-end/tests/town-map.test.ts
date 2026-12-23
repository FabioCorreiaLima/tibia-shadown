import { existsSync, readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { insideWall, pathBlocked, TOWN_LAYOUT } from "../src/realtime/town-map.js";

const GAME_LAYOUT = new URL("../../world/town/data/hub_layout.json", import.meta.url);

describe("town map", () => {
  it("matches the town the Godot project draws", () => {
    if (!existsSync(GAME_LAYOUT)) return; // the Docker image has only the server
    const game = JSON.parse(readFileSync(GAME_LAYOUT, "utf8"));
    expect([...TOWN_LAYOUT.size]).toEqual(game.size);
    expect([...TOWN_LAYOUT.spawn]).toEqual(game.spawn);
    expect(TOWN_LAYOUT.walls.map((w) => [...w])).toEqual(game.walls);
  });

  it("leaves the spawn point, the portal and every NPC reachable", () => {
    const [sx, sy] = TOWN_LAYOUT.spawn;
    expect(insideWall(sx, sy)).toBe(false);
    if (!existsSync(GAME_LAYOUT)) return;
    const game = JSON.parse(readFileSync(GAME_LAYOUT, "utf8"));
    expect(insideWall(game.portal[0], game.portal[1] + 40)).toBe(false);
    for (const npc of game.npcs) expect(insideWall(npc.pos[0], npc.pos[1] + 24)).toBe(false);
  });

  it("blocks a straight line through a wall", () => {
    // The fountain, and the paving beside it.
    expect(pathBlocked(608, 620, 608, 470)).toBe(true);
    expect(pathBlocked(700, 620, 700, 470)).toBe(false);
  });
});
