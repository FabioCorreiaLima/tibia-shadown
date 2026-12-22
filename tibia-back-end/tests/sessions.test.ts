import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { AttemptLimiter } from "../src/shared/attempt-limiter.js";
import { MemoryMailer } from "../src/shared/mail/mailer.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const email = "a@example.com";

async function start() {
  let now = Date.UTC(2026, 11, 18, 18, 0);
  const t = await buildTestApp({ clock: () => now });
  app = t.app;
  const post = (url: string, payload: object) => app.inject({ method: "POST", url, payload });
  const { token } = (await post("/auth/register", { email, password: "senha123" })).json();
  const me = async (with_ = token) => (await app.inject({ method: "GET", url: "/auth/me", headers: { authorization: `Bearer ${with_}` } })).statusCode;
  return { ...t, post, token: token as string, me, pass: (ms: number) => { now += ms; } };
}

describe("sessions", () => {
  it("end when the password changes", async () => {
    const t = await start();
    expect(await t.me()).toBe(200);
    await t.post("/auth/forgot-password", { email });
    const code = /(\d{6})/.exec((t.mailer as MemoryMailer).sent.at(-1)!.text)![1]!;
    expect((await t.post("/auth/reset-password", { email, code, password: "outra-senha" })).statusCode).toBe(200);
    expect(await t.me()).toBe(401);
    const { token } = (await t.post("/auth/login", { email, password: "outra-senha" })).json();
    expect(await t.me(token)).toBe(200);
  });

  it("don't start from an old password that was still being checked when it changed", async () => {
    const t = await start();
    await t.post("/auth/forgot-password", { email });
    const code = /(\d{6})/.exec((t.mailer as MemoryMailer).sent.at(-1)!.text)![1]!;
    const touch = t.users.touchLastLogin.bind(t.users);
    t.users.touchLastLogin = async () => {
      t.users.touchLastLogin = touch;
      await t.post("/auth/reset-password", { email, code, password: "outra-senha" });
      return touch();
    };
    const { token } = (await t.post("/auth/login", { email, password: "senha123" })).json();
    expect(await t.me(token)).toBe(401);
  });

  it("aren't kept alive by a read that began before the password changed", async () => {
    const t = await start();
    await t.post("/auth/forgot-password", { email });
    const code = /(\d{6})/.exec((t.mailer as MemoryMailer).sent.at(-1)!.text)![1]!;
    const find = t.users.findById.bind(t.users);
    t.users.findById = async (id) => {
      t.users.findById = find;
      const old = { ...(await find(id))! };
      await t.post("/auth/reset-password", { email, code, password: "outra-senha" });
      return old;
    };
    expect(await t.me()).toBe(401);
    expect(await t.me()).toBe(401);
  });

  it("end within a minute for an account banned on the site", async () => {
    const t = await start();
    expect(await t.me()).toBe(200);
    t.users.users[0]!.isActive = false;
    t.pass(60_000);
    expect(await t.me()).toBe(403);
  });

  it("refuse a token made without the password's mark, as the older ones were", async () => {
    const t = await start();
    const claims = app.jwt.decode<{ sub: string; accountId: number }>(t.token)!;
    const old = app.jwt.sign({ sub: claims.sub, accountId: claims.accountId } as never);
    expect(await t.me(old)).toBe(401);
  });
});

describe("attempts", () => {
  it("run out for one e-mail even when each comes from another address", async () => {
    const t = await start();
    const answers: number[] = [];
    for (let i = 0; i < 101; i++) {
      answers.push((await app.inject({ method: "POST", url: "/auth/login", remoteAddress: `10.0.0.${i}`, payload: { email, password: "errada" } })).statusCode);
    }
    expect(answers.slice(0, 100).every((s) => s === 401)).toBe(true);
    expect(answers[100]).toBe(429);
    expect((await t.post("/auth/login", { email: "outra@example.com", password: "errada" })).statusCode).toBe(401);
  });

  it("come back after the window, or at once after a success", () => {
    let now = 0;
    const limiter = new AttemptLimiter(2, 1_000, () => now);
    limiter.hit("a");
    limiter.hit("a");
    expect(() => limiter.hit("a")).toThrow();
    now = 1_001;
    limiter.hit("a");
    limiter.hit("a");
    limiter.forget("a");
    expect(() => limiter.hit("a")).not.toThrow();
  });
});
