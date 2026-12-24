import { describe, expect, it } from "vitest";
import type { ContentItem } from "../src/modules/content/content.repository.js";
import { protectionOf, skillOf, weaponElement } from "../src/modules/inventory/gear-effects.js";

const item = (over: Partial<ContentItem>) => over as ContentItem;
const catalog = {
  espada: item({ element: "holy" }), faca: item({}), arco_velho: item({}), flecha: item({ element: "ice" }),
  capa: item({ protects: { fire: 25, ice: -4 } }), anel: item({ protects: { fire: 10, ice: -2 } }),
};

describe("what the gear does", () => {
  it("reads the skill points of a piece", () => {
    expect([skillOf(item({ bonus: "+3 habilidade, +10 velocidade" })), skillOf(item({ bonus: "+50 vida" })), skillOf(item({}))]).toEqual([3, 0, 0]);
  });

  it("takes the element from the weapon, and from the arrow in a bow", () => {
    expect(weaponElement({ weapon: "espada", ammo: "flecha" }, catalog)).toBe("holy");
    expect(weaponElement({ weapon: "arco_velho", ammo: "flecha" }, catalog)).toBe("ice");
    expect([weaponElement({ weapon: "faca" }, catalog), weaponElement({}, catalog)]).toEqual(["physical", "physical"]);
  });

  it("adds the protections up to the limit", () => {
    expect(protectionOf({ body: "capa", ring: "anel" }, catalog)).toEqual({ fire: 0.3, ice: -0.06 });
  });
});
