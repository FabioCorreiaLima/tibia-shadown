import { describe, expect, it } from "vitest";
import { invaderSpots, RAID_RULES, WorldRaid } from "../src/realtime/world-raid.js";
import { insideWall } from "../src/realtime/town-map.js";

// 21:30 in Brasília on 2026-12-18 is 00:30 UTC on the 19th: inside the night invasion.
const DURING = Date.UTC(2026, 11, 19, 0, 30);
const WINDOW_END = Date.UTC(2026, 11, 19, 1, 0);
const OUTSIDE = Date.UTC(2026, 11, 18, 18, 0);

describe("world invasion", () => {
  it("puts invaders only on free ground around the square", () => {
    const spots = invaderSpots();
    expect(spots.length).toBeGreaterThanOrEqual(RAID_RULES.maxInvaders);
    for (const [x, y] of spots) expect(insideWall(x, y)).toBe(false);
  });

  it("starts once per event window, with more invaders for more players", () => {
    const raid = new WorldRaid();
    expect(raid.update(OUTSIDE, 3)).toEqual({});
    expect(raid.active).toBe(false);
    expect(raid.update(DURING, 3).started).toBe(true);
    expect(raid.view().invaders).toHaveLength(RAID_RULES.baseInvaders + 3 * RAID_RULES.perPlayer);
    expect(raid.update(DURING + 1000, 3)).toEqual({});
  });

  it("checks range, pays by damage, and only the boss's defeat wins", () => {
    const raid = new WorldRaid();
    raid.update(DURING, 0);
    const invaders = raid.view().invaders;
    expect(raid.hit(1, 10, invaders[0]!.id, 0, 0).dealt).toBe(0);
    for (const inv of invaders) {
      while (raid.view().invaders.some((i) => i.id === inv.id)) {
        const r = raid.hit(1, 50, inv.id, inv.x, inv.y);
        expect(r.dealt).toBeGreaterThan(0);
        expect(r.ended).toBeUndefined();
      }
      // A second helper lands one hit on the second invader only.
      if (inv === invaders[0]) raid.hit(2, 1, invaders[1]!.id, invaders[1]!.x, invaders[1]!.y);
    }
    // The monsters are gone: the boss is alone in the square, and it can be killed.
    expect(raid.active).toBe(true);
    const [boss, ...others] = raid.view().invaders;
    expect(others).toEqual([]);
    expect(RAID_RULES.bosses).toContain(boss!.boss);
    expect(insideWall(boss!.x, boss!.y)).toBe(false);
    let end;
    let hits = 0;
    while (!end && hits < 500) {
      end = raid.hit(1, 50, boss!.id, boss!.x, boss!.y).ended;
      hits++;
    }
    // Two helpers sized it; the strong one alone needs a little over its own share.
    expect(hits).toBeGreaterThanOrEqual(RAID_RULES.bossHitsPerHelper);
    expect(hits).toBeLessThan(2 * RAID_RULES.bossHitsPerHelper);
    expect(end?.won).toBe(true);
    expect(raid.active).toBe(false);
    const top = end!.payouts.find((p) => p.playerId === 1)!;
    const small = end!.payouts.find((p) => p.playerId === 2)!;
    expect(top.gold).toBe(RAID_RULES.winGold);
    expect(top.gems).toBe(RAID_RULES.winGems);
    expect(small.gold).toBeLessThan(top.gold);
    expect(small.gold).toBeGreaterThan(0);
    // The same window does not start again after a win.
    expect(raid.update(DURING + 5000, 0)).toEqual({});
  });

  it("ends without gems when the window closes with invaders standing", () => {
    const raid = new WorldRaid();
    raid.update(DURING, 0);
    const inv = raid.view().invaders[0]!;
    raid.hit(7, 5, inv.id, inv.x, inv.y);
    const { ended } = raid.update(WINDOW_END, 0);
    expect(ended?.won).toBe(false);
    expect(ended?.payouts).toEqual([expect.objectContaining({ playerId: 7, gold: RAID_RULES.loseGold, gems: 0 })]);
  });
});
