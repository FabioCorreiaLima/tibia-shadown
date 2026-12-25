import { insideWall, TOWN_LAYOUT } from "./town-map.js";

/** The numbers of the world invasion (see world-raid.ts). */
export const RAID_RULES = {
  /** Timed events whose key starts with this start an invasion. */
  eventPrefix: "invasao",
  /** The middle of the ring the invaders stand on: just south of the fountain. */
  center: [608, 600] as const,
  rings: [150, 230] as const,
  baseInvaders: 6,
  perPlayer: 2,
  maxInvaders: 20,
  invaderHealth: 400,
  /** How close, in pixels, a character must stand to hit an invader: the reach of a bow or a wand, plus a little. */
  hitRange: 400,
  /** Where the way to the boss opens, clear of the fountain. */
  portal: [608, 628] as const,
  /** How close to the portal a character must stand to go in. */
  portalRange: 110,
  /** One of these waits behind the portal when the monsters fall; the game knows them by these ids. */
  bosses: ["abyssal_behemoth", "thorn_matriarch", "crowned_beholder", "glacial_colossus", "ossuary_king", "bell_gargoyle",
    "stained_glass_knight", "dune_scarab", "armored_crab", "magma_smith", "storm_griffin", "ore_golem"],
  hitsPerSecond: 3,
  damageBase: 10,
  damagePerLevel: 2,
  winGold: 150,
  loseGold: 60,
  winGems: 3,
} as const;

export type RaidRules = typeof RAID_RULES;

export interface RaidPayout { playerId: number; gold: number; gems: number; damage: number }

/** Free spots on two rings around the square, away from walls and the edges. */
export function invaderSpots(rules: RaidRules = RAID_RULES): [number, number][] {
  const spots: [number, number][] = [];
  const [cx, cy] = rules.center;
  const [width, height] = TOWN_LAYOUT.size;
  for (const radius of rules.rings) {
    const count = Math.round((2 * Math.PI * radius) / 70);
    for (let i = 0; i < count; i++) {
      const a = (2 * Math.PI * i) / count + (radius === rules.rings[0] ? 0 : Math.PI / count);
      const x = Math.round(cx + Math.cos(a) * radius);
      const y = Math.round(cy + Math.sin(a) * radius);
      if (x < 80 || y < 80 || x > width - 80 || y > height - 80) continue;
      if (insideWall(x, y) || insideWall(x - 12, y) || insideWall(x + 12, y) || insideWall(x, y - 16) || insideWall(x, y + 8)) continue;
      spots.push([x, y]);
    }
  }
  return spots;
}

/**
 * What each one who helped gets, from the damage each did: more for more
 * damage, and gems only to those who hurt the boss of a won invasion.
 */
export function raidPayouts(damage: ReadonlyMap<number, number>, won: boolean, hurtBoss: (playerId: number) => boolean,
    rules: RaidRules = RAID_RULES): RaidPayout[] {
  const helpers = [...damage].filter(([, done]) => done > 0);
  // A fair share is the damage each helper would do if all did the same.
  const fairShare = helpers.reduce((sum, [, done]) => sum + done, 0) / Math.max(1, helpers.length);
  const base = won ? rules.winGold : rules.loseGold;
  return helpers.map(([playerId, done]) => ({
    playerId,
    damage: done,
    gold: Math.round(base * (0.4 + 0.6 * Math.min(1, done / fairShare))),
    gems: won && hurtBoss(playerId) ? rules.winGems : 0,
  }));
}
