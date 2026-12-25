import { describe, expect, it } from "vitest";
import { invaderSpots, RAID_RULES } from "../src/realtime/raid-rules.js";
import { WorldRaid } from "../src/realtime/world-raid.js";
import { RAID_ARENA_RULES } from "../src/realtime/raid-arena.js";
import { insideWall } from "../src/realtime/town-map.js";

// 21:30 in Brasília on 2026-12-18 is 00:30 UTC on the 19th: inside the night invasion.
const DURING = Date.UTC(2026, 11, 19, 0, 30);
const WINDOW_END = Date.UTC(2026, 11, 19, 1, 0);
const OUTSIDE = Date.UTC(2026, 11, 18, 18, 0);

describe("world invasion", () => {
  it("puts invaders only on free ground around the square", () => {
    const spots = invaderSpots();
    expect(spots.length).toBeGreaterThanOrEqual(RAID_RULES.maxInvaders);
    for (const [x, y] of [...spots, RAID_RULES.portal]) expect(insideWall(x, y)).toBe(false);
  });

  it("starts once per event window, with more invaders for more players", () => {
    const raid = new WorldRaid();
    expect(raid.update(OUTSIDE, 3)).toEqual({});
    expect(raid.active).toBe(false);
    expect(raid.update(DURING, 3).started).toBe(true);
    expect(raid.view().invaders).toHaveLength(RAID_RULES.baseInvaders + 3 * RAID_RULES.perPlayer);
    expect(raid.update(DURING + 1000, 3)).toEqual({});
  });

  /** Fells every monster of the square with character 1; character 2 lends one hit. */
  function clearSquare(raid: WorldRaid) {
    const invaders = raid.view().invaders;
    raid.hit(2, 1, invaders[1]!.id, invaders[1]!.x, invaders[1]!.y);
    for (const inv of invaders) {
      while (raid.view().invaders.some((i) => i.id === inv.id)) {
        const r = raid.hit(1, 50, inv.id, inv.x, inv.y);
        expect(r.dealt).toBeGreaterThan(0);
        expect(r.ended).toBeUndefined();
      }
    }
  }

  it("checks range, opens the portal when the square is clear, and only the boss's defeat wins", () => {
    const raid = new WorldRaid();
    raid.update(DURING, 0);
    expect(raid.hit(1, 10, raid.view().invaders[0]!.id, 0, 0).dealt).toBe(0);
    expect(raid.view().portal).toBeNull();
    clearSquare(raid);
    expect(raid.active).toBe(true);
    expect(raid.view().invaders).toEqual([]);
    expect(RAID_RULES.bosses).toContain(raid.view().portal?.boss);

    const { id } = raid.arena.view()!;
    const near = [320, 300] as const;
    // Nobody came in yet: there is nothing to hit.
    expect(raid.hitBoss(1, 50, id, ...near)).toEqual({ dealt: 0 });
    raid.welcome(1, 50);
    raid.welcome(1, 50);
    const { max } = raid.arena.view()!;
    expect(max).toBe((RAID_RULES.damageBase + 50 * RAID_RULES.damagePerLevel) * RAID_ARENA_RULES.hitsPerFighter);
    expect(raid.hitBoss(1, 50, id + 1, ...near).dealt).toBe(0);
    let end;
    let hits = 0;
    while (!end && hits < 500) {
      end = raid.hitBoss(1, 50, id, ...near).ended;
      hits++;
    }
    expect(hits).toBe(RAID_ARENA_RULES.hitsPerFighter);
    expect(end?.won).toBe(true);
    expect(raid.active).toBe(false);
    expect(raid.arena.isOpen).toBe(false);
    const top = end!.payouts.find((p) => p.playerId === 1)!;
    const small = end!.payouts.find((p) => p.playerId === 2)!;
    expect([top.gold, top.gems]).toEqual([RAID_RULES.winGold, RAID_RULES.winGems]);
    // Who only helped in the square gets gold; the gems are for who faced the boss.
    expect(small.gold).toBeGreaterThan(0);
    expect(small.gold).toBeLessThan(top.gold);
    expect(small.gems).toBe(0);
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
