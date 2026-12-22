import type { FastifyInstance } from "fastify";
import { afterEach, describe, expect, it } from "vitest";
import { REMEMBER_RULES } from "../src/modules/auth/remembered-login.service.js";
import { MemoryMailer } from "../src/shared/mail/mailer.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const DAY = 86_400_000;
const email = "a@example.com";

async function start() {
  let now = Date.UTC(2026, 11, 22, 18, 0);
  const t = await buildTestApp({ clock: () => now });
  app = t.app;
  const post = async (url: string, payload?: object, token?: string) => {
    const res = await app.inject({ method: "POST", url, payload, headers: token ? { authorization: `Bearer ${token}` } : {} });
    return { status: res.statusCode, body: res.json() };
  };
  const session = (await post("/auth/register", { email, password: "senha123" })).body.token as string;
  const remember = async () => (await post("/auth/remember", {}, session)).body.token as string;
  const resume = (token: string) => post("/auth/resume", { token });
  return { ...t, post, session, remember, resume, pass: (ms: number) => { now += ms; } };
}

describe("a device that stays signed in", () => {
  it("comes back without the password and keeps only a hash on the server", async () => {
    const t = await start();
    const token = await t.remember();
    expect(JSON.stringify(t.rememberedRepo.logins)).not.toContain(token);
    const back = await t.resume(token);
    expect(back.body.user.email).toBe(email);
    const me = await app.inject({ method: "GET", url: "/auth/me", headers: { authorization: `Bearer ${back.body.token}` } });
    expect(me.statusCode).toBe(200);
    // The token of the device is not a session.
    expect((await app.inject({ method: "GET", url: "/auth/me", headers: { authorization: `Bearer ${token}` } })).statusCode).toBe(401);
  });

  it("is forgotten on sign out, without use for 30 days and with a wrong token", async () => {
    const t = await start();
    const [a, b] = [await t.remember(), await t.remember()];
    expect((await t.post("/auth/forget", { token: a })).status).toBe(200);
    expect((await t.resume(a)).status).toBe(401);
    // Each return counts the days again.
    for (let i = 0; i < 2; i++) {
      t.pass((REMEMBER_RULES.days - 1) * DAY);
      expect((await t.resume(b)).status).toBe(200);
    }
    t.pass(REMEMBER_RULES.days * DAY);
    expect((await t.resume(b)).status).toBe(401);
    expect((await t.resume("x".repeat(43))).status).toBe(401);
    expect((await t.resume("")).status).toBe(400);
  });

  it("ends with a new password", async () => {
    const t = await start();
    const token = await t.remember();
    await t.post("/auth/forgot-password", { email });
    const code = /(\d{6})/.exec((t.mailer as MemoryMailer).sent.at(-1)!.text)![1]!;
    await t.post("/auth/reset-password", { email, code, password: "outra-senha" });
    expect((await t.resume(token)).status).toBe(401);
    expect(t.rememberedRepo.logins).toEqual([]);
  });

  it("waits while the account is banned", async () => {
    const t = await start();
    const token = await t.remember();
    t.users.users[0]!.banUntil = new Date(Date.UTC(2026, 11, 23, 18, 0));
    expect((await t.resume(token)).status).toBe(403);
    t.pass(2 * DAY);
    expect((await t.resume(token)).status).toBe(200);
  });

  it("is one of at most five, the oldest leaves", async () => {
    const t = await start();
    const tokens: string[] = [];
    for (let i = 0; i <= REMEMBER_RULES.maxDevices; i++) tokens.push(await t.remember());
    expect((await t.resume(tokens[0]!)).status).toBe(401);
    expect((await t.resume(tokens[1]!)).status).toBe(200);
  });

  it("can only be asked for right after signing in", async () => {
    const t = await start();
    expect((await t.post("/auth/remember", {})).status).toBe(401);
    const { sub, accountId, pwd } = app.jwt.verify<{ sub: string; accountId: number; pwd: string }>(t.session);
    const old = app.jwt.sign({ sub, accountId, pwd, iat: Math.floor(Date.now() / 1000) - 3600 });
    expect((await t.post("/auth/remember", {}, old)).body.error).toBe("LOGIN_TOO_OLD");
  });
});
