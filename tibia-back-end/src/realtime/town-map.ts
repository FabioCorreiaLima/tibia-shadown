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
    [105, 290, 134, 84],
    [254, 314, 136, 84],
    [758, 172, 96, 70],
    [754, 354, 132, 84],
    [906, 320, 132, 84],
    [91, 568, 146, 78],
    [281, 662, 142, 76],
    [940, 628, 120, 84],
    [545, 505, 126, 62],
    [146, 946, 136, 46],
    [336, 896, 120, 58],
    [466, 588, 40, 10],
    [722, 604, 40, 10],
    [699, 408, 34, 18],
    [558, 702, 16, 8],
    [514, 452, 12, 8],
    [694, 642, 12, 8],
    [550, 312, 12, 8],
    [444, 556, 12, 8],
    [676, 796, 12, 8],
    [501, 196, 14, 8],
    [701, 196, 14, 8],
    [721, 190, 42, 16],
    [453, 200, 34, 12],
    [386, 546, 44, 18],
    [330, 530, 44, 18],
    [397, 390, 34, 12],
    [403, 412, 42, 16],
    [271, 532, 42, 14],
    [101, 429, 34, 12],
    [81, 378, 34, 12],
    [246, 436, 12, 8],
    [722, 454, 44, 10],
    [875, 432, 42, 16],
    [1051, 398, 34, 12],
    [1043, 420, 14, 8],
    [1075, 414, 42, 14],
    [900, 530, 12, 8],
    [429, 730, 34, 12],
    [241, 724, 42, 16],
    [79, 678, 30, 10],
    [246, 624, 32, 12],
    [446, 790, 12, 8],
    [1086, 614, 16, 6],
    [1117, 628, 14, 6],
    [1090, 653, 13, 8],
    [1081, 698, 14, 6],
    [1114, 676, 16, 6],
    [1112, 714, 13, 8],
    [1065, 740, 46, 8],
    [906, 696, 12, 8],
    [1095, 571, 18, 10],
    [293, 1008, 42, 16],
    [463, 962, 42, 14],
    [99, 1002, 34, 12],
    [727, 902, 46, 8],
    [778, 902, 46, 8],
    [880, 902, 46, 8],
    [931, 902, 46, 8],
    [994, 928, 44, 10],
    [1001, 978, 30, 10],
    [705, 918, 14, 8],
    [550, 1040, 12, 8],
    [660, 1040, 12, 8],
    [245, 207, 34, 14],
    [114, 201, 16, 10],
    [406, 225, 16, 10],
    [372, 159, 16, 10],
    [949, 217, 34, 14],
    [1084, 233, 16, 10],
    [1044, 167, 16, 10],
    [453, 347, 34, 14],
    [100, 823, 16, 10],
    [189, 827, 34, 14],
    [1073, 853, 34, 14],
    [1104, 1017, 16, 10],
    [469, 847, 34, 14],
    [746, 833, 16, 10],
    [835, 621, 34, 14],
    [310, 229, 40, 14],
    [888, 246, 32, 12],
    [670, 335, 40, 14],
    [445, 285, 30, 12],
    [762, 593, 40, 14],
    [915, 581, 30, 12],
    [964, 819, 40, 14],
    [726, 1034, 32, 12],
    [821, 1037, 30, 12],
    [1105, 754, 32, 12],
    [1111, 949, 32, 12],
    [1106, 899, 32, 12],
    [73, 815, 32, 12],
    [1112, 1015, 30, 12],
    [68, 328, 40, 14],
    [1104, 732, 40, 14],
    [67, 715, 30, 12],
    [76, 742, 40, 14],
    [67, 255, 30, 12],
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
