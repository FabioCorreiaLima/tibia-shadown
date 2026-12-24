import { describe, expect, it } from "vitest";
import type { ContentItem } from "../src/modules/content/content.repository.js";
import { addItem, canFit, type ItemCatalog, type PlayerItems } from "../src/modules/inventory/bag.js";

const catalog: ItemCatalog = {
  arrow: { stack: 100, vocations: [] } as unknown as ContentItem,
  sword: { slot: "weapon", vocations: [] } as unknown as ContentItem,
};
const bagOf = (slots: number, ...arrows: number[]): PlayerItems => ({ slots, bag: arrows.map((qty) => ({ id: "arrow", qty })), equipment: {}, ammo: 0 });
const amounts = (items: PlayerItems) => items.bag.map((s) => s.qty);

describe("the stacks of the bag", () => {
  it("fill up before a new one is opened", () => {
    const items = bagOf(3, 95, 40);
    expect(addItem(items, catalog, "arrow", 70)).toBe(true);
    expect(amounts(items)).toEqual([100, 100, 5]);
  });

  it("take what fits in several of them when the bag has no free slot", () => {
    const items = bagOf(2, 95, 95);
    expect(canFit(items, catalog, "arrow", 10)).toBe(true);
    expect(addItem(items, catalog, "arrow", 10)).toBe(true);
    expect(amounts(items)).toEqual([100, 100]);
  });

  it("change nothing when it doesn't all fit", () => {
    const items = bagOf(2, 95, 95);
    expect(addItem(items, catalog, "arrow", 11)).toBe(false);
    expect(amounts(items)).toEqual([95, 95]);
    expect(addItem(items, catalog, "sword")).toBe(false);
  });
});
