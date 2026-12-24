import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { FEEDBACK_RULES } from "../src/modules/feedback/feedback.service.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

describe("feedback", () => {
  it("keeps what the player writes, up to a number a day", async () => {
    let now = Date.UTC(2026, 11, 24, 12);
    const built = await buildTestApp({ clock: () => now });
    app = built.app;
    const signUp = async (email: string, name: string) => (await app.inject({
      method: "POST", url: "/auth/register", payload: { email, password: "senha123", character: { name, vocation: "Knight" } },
    })).json();
    const mine = await signUp("opina@example.com", "Opina");
    const other = await signUp("outro@example.com", "Outro");
    const send = (payload: object, token = mine.token) => app.inject({
      method: "POST", url: `/players/${mine.player.id}/feedback`, headers: { authorization: `Bearer ${token}` }, payload,
    });

    const first = await send({ kind: "bug", message: "  O portal não abre  " });
    expect(first.statusCode).toBe(201);
    expect(built.feedbackRepo.sent).toMatchObject([{ playerId: mine.player.id, kind: "bug", message: "O portal não abre" }]);

    for (const bad of [{ kind: "bug", message: "    a    " }, { kind: "spam", message: "Uma ideia boa" },
      { kind: "bug", message: "a".repeat(FEEDBACK_RULES.longest + 1) }]) {
      expect((await send(bad)).statusCode).toBe(400);
    }
    expect((await send({ kind: "praise", message: "Muito bom" }, other.token)).statusCode).toBeGreaterThanOrEqual(403);
    expect(built.feedbackRepo.sent).toHaveLength(1);

    for (let i = 1; i < FEEDBACK_RULES.mostPerDay; i++) await send({ kind: "suggestion", message: `Ideia ${i}` });
    const over = await send({ kind: "suggestion", message: "Mais uma ideia" });
    expect([over.statusCode, over.json().error]).toEqual([429, "FEEDBACK_LIMIT"]);
    now += 25 * 60 * 60 * 1000;
    // The session lasts a day too, so the player signs in again.
    const again = (await app.inject({ method: "POST", url: "/auth/login", payload: { email: "opina@example.com", password: "senha123" } })).json();
    expect((await send({ kind: "suggestion", message: "Mais uma ideia" }, again.token)).statusCode).toBe(201);
  });
});
