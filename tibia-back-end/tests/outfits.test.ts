import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";

describe("outfits", () => {
  let app: FastifyInstance;
  afterEach(async () => app?.close());

  async function character(email: string, name: string, vocationId = 2) {
    const reg = await app.inject({ method: "POST", url: "/auth/register", payload: { email, password: "senha123", name } });
    const token = reg.json().token as string;
    const created = await app.inject({
      method: "POST", url: "/players", headers: { authorization: `Bearer ${token}` }, payload: { name, vocationId },
    });
    return { token, playerId: created.json().id as number };
  }

  it("starts everyone in the adventurer's outfit and sells each outfit once, for gems", async () => {
    const built = await buildTestApp();
    app = built.app;
    const a = await character("traje-a@example.com", "Rosa");
    const auth = { authorization: `Bearer ${a.token}` };

    const start = await app.inject({ method: "GET", url: `/players/${a.playerId}/outfits`, headers: auth });
    expect(start.statusCode).toBe(200);
    expect(start.json()).toMatchObject({ owned: ["aventureiro"], worn: "aventureiro", gems: 30 });
    expect(start.json().catalog.length).toBeGreaterThanOrEqual(8);

    // Wearing one that was not bought is refused.
    const early = await app.inject({ method: "POST", url: `/players/${a.playerId}/outfits/wear`, headers: auth, payload: { outfit: "rubi" } });
    expect(early.json().error).toBe("OUTFIT_NOT_OWNED");

    const bought = await app.inject({ method: "POST", url: `/players/${a.playerId}/outfits/buy`, headers: auth, payload: { outfit: "rubi" } });
    expect(bought.statusCode).toBe(200);
    expect(bought.json()).toMatchObject({ owned: ["aventureiro", "rubi"], worn: "rubi", gems: 5 });
    expect(built.playerRepo.players.find((p) => p.id === a.playerId)!.outfitName).toBe("rubi");

    const again = await app.inject({ method: "POST", url: `/players/${a.playerId}/outfits/buy`, headers: auth, payload: { outfit: "rubi" } });
    expect(again.json().error).toBe("OUTFIT_OWNED");
    const poor = await app.inject({ method: "POST", url: `/players/${a.playerId}/outfits/buy`, headers: auth, payload: { outfit: "ouro_real" } });
    expect(poor.json().error).toBe("NOT_ENOUGH_GEMS");
    const unknown = await app.inject({ method: "POST", url: `/players/${a.playerId}/outfits/buy`, headers: auth, payload: { outfit: "nada" } });
    expect(unknown.statusCode).toBe(404);

    // Back to the free outfit, and to the bought one, at no cost.
    const plain = await app.inject({ method: "POST", url: `/players/${a.playerId}/outfits/wear`, headers: auth, payload: { outfit: "aventureiro" } });
    expect(plain.json()).toMatchObject({ worn: "aventureiro", gems: 5 });
    expect(built.playerRepo.players.find((p) => p.id === a.playerId)!.outfitName).toBe("");
    const red = await app.inject({ method: "POST", url: `/players/${a.playerId}/outfits/wear`, headers: auth, payload: { outfit: "rubi" } });
    expect(red.json()).toMatchObject({ worn: "rubi", gems: 5 });

    // Only the owner of the character.
    const b = await character("traje-b@example.com", "Lino");
    const other = await app.inject({ method: "POST", url: `/players/${a.playerId}/outfits/wear`, headers: { authorization: `Bearer ${b.token}` }, payload: { outfit: "aventureiro" } });
    expect(other.statusCode).toBe(403);
  });

  it("keeps the outfits drawn for one vocation to that vocation", async () => {
    const built = await buildTestApp();
    app = built.app;
    const outfitsOf = async (c: { token: string; playerId: number }) =>
      (await app.inject({ method: "GET", url: `/players/${c.playerId}/outfits`, headers: { authorization: `Bearer ${c.token}` } }))
        .json().catalog.map((o: { key: string }) => o.key) as string[];
    const knight = await character("traje-c@example.com", "Bruna", 1);
    const paladin = await character("traje-d@example.com", "Caio", 3);
    expect(await outfitsOf(knight)).toContain("cavaleiro_sombrio");
    expect(await outfitsOf(knight)).not.toContain("arqueiro_celeste");
    expect(await outfitsOf(paladin)).toEqual(expect.arrayContaining(["rubi", "arqueiro_encapuzado", "arqueiro_celeste", "arqueiro_espectral"]));
    for (const action of ["buy", "wear"]) {
      const res = await app.inject({
        method: "POST", url: `/players/${paladin.playerId}/outfits/${action}`,
        headers: { authorization: `Bearer ${paladin.token}` }, payload: { outfit: "cavaleiro_sombrio" },
      });
      expect(res.json().error).toBe("OUTFIT_NOT_FOUND");
    }
  });
});
