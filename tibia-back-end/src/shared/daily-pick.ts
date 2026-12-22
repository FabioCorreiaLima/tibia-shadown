import { createHash } from "node:crypto";

/**
 * Puts the list in an order that depends only on `seed` (a day, sometimes with
 * a character), so every server picks the same ones and they change daily.
 */
export function dailyOrder<T>(list: readonly T[], seed: string, keyOf: (item: T) => string): T[] {
  return list
    .map((item) => ({ item, rank: createHash("sha256").update(`${seed}:${keyOf(item)}`).digest("hex") }))
    .sort((a, b) => (a.rank < b.rank ? -1 : a.rank > b.rank ? 1 : 0))
    .map((r) => r.item);
}
