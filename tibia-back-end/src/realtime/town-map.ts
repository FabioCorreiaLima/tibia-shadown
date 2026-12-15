/**
 * The town's solid blocks, copied from world/town/data/hub_layout.json in the
 * Godot project. A test checks that the two stay the same, so edit the JSON
 * and run `npm run sync:town` after changing the town.
 */
export const TOWN_LAYOUT = {
  size: [1536, 1280] as const,
  spawn: [784, 896] as const,
  /** Each wall is [left, top, width, height], as hub_world.gd reads them. */
  walls: [
    [736, 640, 96, 64],
    [256, 256, 288, 224],
    [992, 256, 288, 224],
    [256, 896, 288, 224],
    [992, 896, 288, 224],
    [548, 396, 24, 20],
    [548, 428, 24, 20],
    [580, 428, 24, 20],
    [228, 428, 24, 20],
    [1316, 428, 24, 20],
    [1348, 428, 24, 20],
    [548, 1068, 24, 20],
    [228, 1068, 24, 20],
    [1316, 1068, 24, 20],
    [1348, 1068, 24, 20],
    [964, 1068, 24, 20],
    [516, 652, 24, 20],
    [484, 620, 24, 20],
    [484, 748, 24, 20],
    [676, 972, 24, 20],
    [868, 396, 24, 20],
    [644, 396, 24, 20],
    [900, 972, 24, 20],
    [0, 0, 1536, 64],
    [0, 1216, 1536, 64],
    [0, 0, 64, 1280],
    [1472, 0, 64, 1280],
    [148, 628, 24, 16],
    [180, 756, 24, 16],
    [1332, 596, 24, 16],
    [1364, 756, 24, 16],
    [628, 1108, 24, 16],
    [884, 1108, 24, 16],
    [96, 160, 576, 32],
    [896, 160, 544, 32],
    [704, 64, 32, 64],
    [832, 64, 32, 64],
  ] as ReadonlyArray<readonly [number, number, number, number]>,
};

/**
 * The player's body in Godot is a 5 px circle placed 5 px above its position.
 * The server forgives 3 of those pixels, so rounding and lag never trip it.
 */
const BODY = 2;
const BODY_OFFSET_Y = -5;

/** True when a player standing at x, y would be inside a wall. */
export function insideWall(x: number, y: number, walls = TOWN_LAYOUT.walls): boolean {
  const by = y + BODY_OFFSET_Y;
  for (const [left, top, w, h] of walls) {
    if (x > left - BODY && x < left + w + BODY && by > top - BODY && by < top + h + BODY) return true;
  }
  return false;
}

/** True when walking straight from one point to the other goes through a wall. */
export function pathBlocked(x0: number, y0: number, x1: number, y1: number, walls = TOWN_LAYOUT.walls): boolean {
  const steps = Math.max(1, Math.ceil(Math.hypot(x1 - x0, y1 - y0) / 4));
  for (let i = 1; i <= steps; i++) {
    const t = i / steps;
    if (insideWall(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, walls)) return true;
  }
  return false;
}
