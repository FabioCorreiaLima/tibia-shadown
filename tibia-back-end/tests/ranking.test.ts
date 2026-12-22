import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { bracketOfLevel } from "../src/modules/ranking/ranking.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

describe("ranking by level range", () => {
  it("orders by level and experience, splits by level range and finds the character's place", async () => {
    const built = await buildTestApp();
    app = built.app;
    const tokens: string[] = [];
    for (const [i, name] of ["Ana", "Bia", "Caio", "Duda"].entries()) {
      const reg = await app.inject({
        method: "POST", url: "/auth/register",
        payload: { email: `r${i}@example.com`, password: "senha123", name: "Fabio", character: { name, vocation: "Knight" } },
      });
      tokens.push(reg.json().token as string);
    }
    const byName = (name: string) => built.playerRepo.players.find((p) => p.name === name)!;
    Object.assign(byName("Ana"), { level: 12, experience: 50 });
    Object.assign(byName("Bia"), { level: 12, experience: 90 });
    Object.assign(byName("Caio"), { level: 3, experience: 1 });
    Object.assign(byName("Duda"), { level: 61, experience: 0 });

    const all = (await app.inject({ method: "GET", url: "/ranking" })).json();
    expect(all.items.map((p: { name: string; position: number }) => `${p.position}:${p.name}`)).toEqual(["1:Duda", "2:Bia", "3:Ana", "4:Caio"]);
    expect(all.brackets.map((b: { key: string }) => b.key)).toEqual(["todos", "1-9", "10-29", "30-49", "50-100", "101-200", "201-300", "301-400"]);

    const mid = (await app.inject({ method: "GET", url: "/ranking?bracket=10-29" })).json();
    expect(mid.items.map((p: { name: string }) => p.name)).toEqual(["Bia", "Ana"]);
    expect(mid.total).toBe(2);
    const page2 = (await app.inject({ method: "GET", url: "/ranking?pageSize=1&page=2" })).json();
    expect(page2.items).toEqual([expect.objectContaining({ position: 2, name: "Bia" })]);

    const ana = byName("Ana");
    const mine = (await app.inject({ method: "GET", url: `/players/${ana.id}/ranking`, headers: auth(tokens[0]!) })).json();
    expect(mine).toEqual({ bracket: "10-29", position: 2, overall: 3 });

    const other = await app.inject({ method: "GET", url: `/players/${ana.id}/ranking`, headers: auth(tokens[1]!) });
    expect(other.statusCode).toBe(403);
    const unknown = await app.inject({ method: "GET", url: "/ranking?bracket=99" });
    expect(unknown.json().error).toBe("BRACKET_NOT_FOUND");
  });

  it("puts each level in one range", () => {
    expect([1, 9, 10, 29, 30, 49, 50, 100, 101, 200, 201, 300, 301, 400].map((l) => bracketOfLevel(l).key)).toEqual(
      ["1-9", "10-29", "30-49", "50-100", "101-200", "201-300", "301-400"].flatMap((key) => [key, key]));
  });
});
