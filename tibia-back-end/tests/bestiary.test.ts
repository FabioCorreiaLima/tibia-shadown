import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { BESTIARY_RULES, believedKills, stepGold, stepsReached } from "../src/modules/bestiary/bestiary-rules.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

describe("bestiary", () => {
  it("counts the steps, and later stages pay more gold", () => {
    expect([99, 100, 499, 500, 2_000, 9_999].map(stepsReached)).toEqual([0, 1, 1, 2, 3, 3]);
    const [first] = BESTIARY_RULES.steps;
    expect(stepGold(first!, 100)).toBeGreaterThan(stepGold(first!, 1));
  });

  it("believes only the monsters of the stage and no more kills than the hunt had", () => {
    const residents = new Set(["bat", "orc"]);
    expect(believedKills({ bat: 10, orc: 5, dragon: 900 }, residents, 80)).toEqual(new Map([["bat", 10], ["orc", 5]]));
    expect(believedKills({ bat: 300, orc: 100 }, residents, 40)).toEqual(new Map([["bat", 30], ["orc", 10]]));
    expect(believedKills({ bat: 3 }, residents, 0)).toEqual(new Map());
  });

  it("pays each step once, all the waiting ones together", async () => {
    const built = await buildTestApp();
    app = built.app;
    const res = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "caca@example.com", password: "senha123", name: "Ana", character: { name: "Cacadora", vocation: "Knight" } },
    });
    const headers = { authorization: `Bearer ${res.json().token}` };
    const id = (await app.inject({ method: "GET", url: "/players", headers })).json().items[0].id as number;
    const claim = () => app.inject({ method: "POST", url: `/players/${id}/bestiary/skeleton/claim`, headers });

    expect((await claim()).json().error).toBe("BESTIARY_NOTHING");
    await built.bestiaryRepo.add(id, new Map([["skeleton", 510]]));
    const before = (await app.inject({ method: "GET", url: `/players/${id}/bestiary`, headers })).json();
    expect(before.monsters[0]).toMatchObject({ key: "skeleton", kills: 510, claimed: 0 });

    const paid = await claim();
    expect(paid.statusCode).toBe(200);
    expect(paid.json().gained).toEqual({ gold: before.monsters[0].gold[0] + before.monsters[0].gold[1], gems: 4 });
    expect(paid.json().monster.claimed).toBe(2);
    expect((await claim()).json().error).toBe("BESTIARY_NOTHING");
    expect((await app.inject({ method: "POST", url: `/players/${id}/bestiary/nobody/claim`, headers })).statusCode).toBe(404);
  });
});
