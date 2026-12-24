/** A place to walk in: its size, its walls and how fast one may go. */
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
