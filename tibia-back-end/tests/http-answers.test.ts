import type { FastifyInstance } from "fastify";
import { afterEach, describe, expect, it } from "vitest";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const signUp = (email: string, name: string) => app.inject({
  method: "POST", url: "/auth/register", payload: { email, password: "senha123", character: { name, vocation: "Knight" } },
});

describe("names", () => {
  it("counts two names that look the same as one, and says which of the two is taken", async () => {
    ({ app } = await buildTestApp());
    expect((await signUp("a@example.com", "  Ana   Maria ")).json().player.name).toBe("Ana Maria");
    for (const same of ["Ana Maria", "ANA MARIA", "ana  maria"]) {
      const res = await signUp("b@example.com", same);
      expect([res.statusCode, res.json().error]).toEqual([409, "NAME_TAKEN"]);
    }
    expect((await signUp("A@example.com", "Outra")).json().error).toBe("EMAIL_TAKEN");
    // The refused tries left no account behind.
    expect((await signUp("b@example.com", "Outra")).statusCode).toBe(201);
  });
});

describe("what the browser may keep", () => {
  it("keeps the public tables for a while and never a player's data or an error", async () => {
    ({ app } = await buildTestApp());
    const token = (await signUp("a@example.com", "Ana")).json().token;
    const control = async (url: string, headers = {}) => (await app.inject({ method: "GET", url, headers })).headers["cache-control"];
    expect(await control("/stages")).toBe("public, max-age=60");
    expect(await control("/stages/none/info")).toBe("no-store");
    expect(await control("/players", { authorization: `Bearer ${token}` })).toBe("no-store");
    expect(await control("/ranking")).toBe("no-store");
  });

  it("answers 304 when the game's content didn't change", async () => {
    ({ app } = await buildTestApp());
    const first = await app.inject({ method: "GET", url: "/content" });
    const etag = String(first.headers.etag);
    const again = await app.inject({ method: "GET", url: "/content", headers: { "if-none-match": `W/${etag}` } });
    expect([again.statusCode, again.body]).toEqual([304, ""]);
    expect((await app.inject({ method: "GET", url: "/content", headers: { "if-none-match": '"another"' } })).statusCode).toBe(200);
  });
});

describe("names every JavaScript object answers to", () => {
  it("are not a merchant, an item, an enchantment or a body slot", async () => {
    ({ app } = await buildTestApp());
    const { token, player } = (await signUp("a@example.com", "Ana")).json();
    const post = async (path: string, payload: object) =>
      (await app.inject({ method: "POST", url: `/players/${player.id}/${path}`, headers: { authorization: `Bearer ${token}` }, payload })).statusCode;
    for (const name of ["constructor", "__proto__", "valueOf"]) {
      expect(await post("shop/buy", { merchant: name, item: "potion_health" })).toBe(404);
      expect(await post("items/unequip", { slot: name })).toBe(400);
      expect(await post("items/lock", { slot: name, locked: true })).toBe(400);
      if (name !== "valueOf") expect(await post("enchantments", { kind: name })).toBe(404);
    }
    expect(await post("shop/buy", { item: "constructor" })).toBe(404);
  });
});
