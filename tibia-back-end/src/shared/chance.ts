import { randomInt } from "node:crypto";

/** A whole number from 0 up to, not including, `max`. Services take one, so tests can decide what comes. */
export type Roll = (max: number) => number;

export const randomRoll: Roll = (max) => randomInt(max);

/** A whole number from `low` to `high`, both included. */
export const between = (roll: Roll, low: number, high: number) => low + roll(high - low + 1);

/** Which of these weights a point from 0 up to their sum falls in; the last one if it is past them all. */
export function indexAt(weights: readonly number[], point: number): number {
  let left = point;
  const index = weights.findIndex((weight) => (left -= weight) < 0);
  return index < 0 ? weights.length - 1 : index;
}
