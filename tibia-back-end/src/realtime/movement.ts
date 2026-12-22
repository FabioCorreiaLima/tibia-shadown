import type { Anim, Direction } from "./protocol.js";
import { insideWall, pathBlocked } from "./town-map.js";

/** Someone who walks, as the server keeps them. */
export interface Mover {
  x: number;
  y: number;
  dir: Direction;
  anim: Anim;
  lastMoveAt: number;
  /** Pixels the character may still move right now; it refills with time. */
  reach: number;
}

export interface Ground {
  width: number;
  height: number;
  /** Each wall is [left, top, width, height]. */
  walls: ReadonlyArray<readonly [number, number, number, number]>;
  /** Highest speed accepted, in pixels per second. */
  maxSpeed: number;
  /** Extra distance forgiven, for network jitter; it comes back with time. */
  moveSlack: number;
}

/**
 * Moves someone to x, y when it is reachable at walking speed and free of
 * walls; false leaves them where they were. The distance allowed fills up with
 * time and every step uses it, so many small messages reach no farther than a
 * few big ones.
 */
export function tryMove(m: Mover, x: number, y: number, dir: Direction, anim: Anim, now: number, ground: Ground): boolean {
  const seconds = Math.max((now - m.lastMoveAt) / 1000, 0);
  m.reach = Math.min(m.reach + ground.maxSpeed * seconds, ground.maxSpeed + ground.moveSlack);
  m.lastMoveAt = now;
  const distance = Math.hypot(x - m.x, y - m.y);
  const inside = x >= 0 && y >= 0 && x <= ground.width && y <= ground.height;
  if (!inside || distance > m.reach || insideWall(x, y, ground.walls) || pathBlocked(m.x, m.y, x, y, ground.walls)) return false;
  m.reach -= distance;
  m.x = Math.round(x * 10) / 10;
  m.y = Math.round(y * 10) / 10;
  m.dir = dir;
  m.anim = anim;
  return true;
}
