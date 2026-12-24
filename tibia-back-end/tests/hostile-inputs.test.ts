import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import type { FastifyInstance } from "fastify";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { cleanLine, cleanLines } from "../src/shared/text.js";
import { addressOf, brokenByHostileInputs, send, WRITE_ROUTES } from "./hostile-inputs.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
let token: string;
let playerId: number;

beforeEach(async () => {
  ({ app } = await buildTestApp({ startLevel: 30, authRateLimit: 100_000 }));
  const made = await send(app, "POST", "/auth/register", undefined, { email: "a@example.com", password: "senha123", character: { name: "Ana", vocation: "Knight" } });
  token = made.json().token;
  playerId = made.json().player.id;
});
afterEach(async () => app.close());

const write = (path: string, body: object) => send(app, "POST", `/players/${playerId}${path}`, token, body);

describe("what comes from outside", () => {
  it("is checked here for every route that changes something", async () => {
    const root = path.resolve(import.meta.dirname, "../src/modules");
    const files = (await readdir(root, { recursive: true })).filter((f) => f.endsWith(".routes.ts"));
    const text = (await Promise.all(files.map((f) => readFile(path.join(root, f), "utf8")))).join("\n");
    const inCode = [...text.matchAll(/app\.(post|put|patch|delete)\("([^"]+)"/g)].map((m) => `${m[1]!.toUpperCase()} ${m[2]}`);
    expect(WRITE_ROUTES.map((r) => `${r.method} ${r.url}`).sort()).toEqual(inCode.sort());
  });

  it("never breaks the server", async () => {
    expect(await brokenByHostileInputs(app, token, playerId)).toEqual([]);
  }, 60_000);

  it("can't have a field the server doesn't know", async () => {
    for (const { method, url, body } of WRITE_ROUTES.filter((r) => r.body)) {
      const res = await send(app, method, addressOf(url, playerId), token, { ...body, quantiy: 5 });
      expect([url, res.statusCode, res.json().error]).toEqual([url, 400, "VALIDATION"]);
    }
  });

  it("needs a login to touch a character", async () => {
    for (const { method, url, body } of WRITE_ROUTES.filter((r) => r.url.startsWith("/players"))) {
      expect([url, (await send(app, method, addressOf(url, playerId), undefined, body)).statusCode]).toEqual([url, 401]);
    }
  });

  it("is small, except for the save", async () => {
    const big = { state: { note: "x".repeat(100_000) } };
    expect((await send(app, "PUT", `/players/${playerId}/state`, token, big)).statusCode).toBe(200);
    const res = await write("/feedback", big);
    expect([res.statusCode, res.json().error]).toEqual([413, "PAYLOAD_TOO_LARGE"]);
  });

  it("names a row by its digits only", async () => {
    for (const id of ["0x1", "1e0", "%201", "01", "1.0"]) {
      expect((await send(app, "GET", `/players/${id}/items`, token)).statusCode).toBe(400);
    }
  });

  it("can't hide a guild's name or turn a text around", async () => {
    // A Hangul filler counts as a letter and draws nothing.
    expect((await write("/guild", { name: "\u3164\u3164\u3164" })).json().error).toBe("GUILD_NAME_INVALID");
    expect(cleanLine("  oi\u202e \u0007 tudo\n bem ", 50)).toBe("oi tudo bem");
    expect(cleanLine("abc😀", 4)).toBe("abc");
    expect(cleanLines("um\n\u200bdois ")).toBe("um\n dois");
    expect((await write("/feedback", { kind: "suggestion", message: "\u200b\u200b\u200b\u200b\u200b\u200b" })).statusCode).toBe(400);
  });
});
