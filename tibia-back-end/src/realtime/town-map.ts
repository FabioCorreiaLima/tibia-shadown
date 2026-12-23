/**
 * The town's solid blocks, copied from world/town/data/hub_layout.json in the
 * Godot project. A test checks that the two stay the same, so edit the JSON
 * and run `npm run sync:town` after changing the town.
 */
export const TOWN_LAYOUT = {
  size: [1216, 1168] as const,
  spawn: [608, 690] as const,
  /** Each wall is [left, top, width, height], as hub_world.gd reads them. */
  walls: [
    [0, 0, 1216, 72],
    [0, 1068, 1216, 100],
    [0, 0, 72, 1168],
    [1144, 0, 72, 1168],
    [518, 168, 148, 32],
    [103, 294, 134, 84],
    [304, 294, 136, 84],
    [778, 294, 132, 84],
    [996, 306, 96, 70],
    [97, 718, 146, 78],
    [301, 720, 142, 76],
    [778, 712, 132, 84],
    [984, 712, 120, 84],
    [545, 505, 126, 62],
    [142, 936, 136, 46],
    [360, 924, 120, 58],
    [480, 444, 40, 10],
    [696, 444, 40, 10],
    [480, 642, 40, 10],
    [696, 642, 40, 10],
    [434, 476, 12, 8],
    [770, 476, 12, 8],
    [434, 602, 12, 8],
    [770, 602, 12, 8],
    [544, 320, 12, 8],
    [660, 320, 12, 8],
    [544, 770, 12, 8],
    [660, 770, 12, 8],
    [501, 196, 14, 8],
    [701, 196, 14, 8],
    [248, 476, 44, 18],
    [78, 476, 44, 18],
    [265, 370, 34, 12],
    [441, 366, 42, 16],
    [449, 392, 42, 14],
    [251, 405, 34, 12],
    [914, 380, 44, 10],
    [733, 366, 42, 16],
    [923, 470, 34, 18],
    [764, 650, 16, 8],
    [253, 788, 30, 10],
    [449, 786, 34, 12],
    [749, 790, 14, 8],
    [919, 786, 34, 12],
    [548, 874, 16, 8],
    [84, 812, 12, 8],
    [1116, 802, 12, 8],
    [289, 982, 42, 16],
    [479, 976, 42, 14],
    [727, 902, 46, 8],
    [778, 902, 46, 8],
    [829, 902, 46, 8],
    [880, 902, 46, 8],
    [931, 902, 46, 8],
    [994, 928, 44, 10],
    [1001, 978, 30, 10],
    [705, 918, 14, 8],
    [500, 1052, 40, 10],
    [460, 1052, 40, 10],
    [676, 1052, 40, 10],
    [716, 1052, 40, 10],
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
