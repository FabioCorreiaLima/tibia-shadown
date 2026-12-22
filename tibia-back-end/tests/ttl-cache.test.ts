import { describe, expect, it } from "vitest";
import { TtlCache } from "../src/shared/ttl-cache.js";

describe("TtlCache", () => {
  it("reads once for everyone who asks together, and again when the time is over", async () => {
    let now = 0;
    let reads = 0;
    const cache = new TtlCache<number>(1000, () => now);
    const load = async () => ++reads;
    expect(await Promise.all([cache.get("a", load), cache.get("a", load)])).toEqual([1, 1]);
    now = 999;
    expect(await cache.get("a", load)).toBe(1);
    now = 1000;
    expect(await cache.get("a", load)).toBe(2);
    cache.clear();
    expect(await cache.get("a", load)).toBe(3);
  });

  it("doesn't keep a failure nor give it to those who waited", async () => {
    const cache = new TtlCache<string>(1000);
    const first = cache.get("a", async () => { throw new Error("down"); });
    const second = cache.get("a", async () => "own read");
    await expect(first).rejects.toThrow("down");
    expect(await second).toBe("own read");
    expect(await cache.get("a", async () => "back")).toBe("back");
  });

  it("forgets the oldest when it is full", async () => {
    let reads = 0;
    const cache = new TtlCache<number>(1000, () => 0, 2);
    const load = async () => ++reads;
    for (const key of ["a", "b", "c"]) await cache.get(key, load);
    expect(await cache.get("c", load)).toBe(3);
    expect(await cache.get("a", load)).toBe(4);
  });
});
