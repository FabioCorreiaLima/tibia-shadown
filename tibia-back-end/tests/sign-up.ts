import type { FastifyInstance } from "fastify";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";

/** A new account with one character, and a way to call its own routes. */
export async function signUp(app: FastifyInstance, name: string) {
  const res = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email: `${name.toLowerCase()}@example.com`, password: "senha123", character: { name, vocation: "Knight" } },
  });
  const { token, player } = res.json() as { token: string; player: { id: number } };
  const call = (method: "GET" | "POST" | "DELETE", path: string, payload?: object) =>
    app.inject({ method, url: `/players/${player.id}${path}`, headers: { authorization: `Bearer ${token}` }, payload });
  return { id: player.id, token, call };
}

/** A shop's worth of items: two swords merchants buy, a potion and something nobody pays for. */
export function fewItems() {
  const item = { name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 20, sell: 5, desc: "", attack: 8, durability: 40 };
  const potion = { name: "x", type: "consumable", rarity: "common", level: 1, vocations: [], price: 20, sell: 5, desc: "", stackable: true, maxStack: 20 };
  return new InMemoryContentRepository({
    version: 1, merchants: [],
    items: Object.entries({ sword_a: item, sword_b: { ...item, sell: 7 }, potion_health: potion, relic: { ...item, sell: 0 } }) as never,
  });
}
