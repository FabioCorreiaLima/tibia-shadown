import { describe, expect, it } from "vitest";
import { buildTestApp } from "./helpers.js";
import { DisabledMailer, MemoryMailer } from "../src/shared/mail/mailer.js";

const email = "reset@example.com";

async function setup(options: { clock?: () => number; mailer?: MemoryMailer | DisabledMailer } = {}) {
  const t = await buildTestApp(options);
  await t.app.inject({ method: "POST", url: "/auth/register", payload: { email, password: "old-pass" } });
  const codeFromMail = () => {
    const mail = (t.mailer as MemoryMailer).sent.at(-1)!;
    return /(\d{6})/.exec(mail.text)![1]!;
  };
  const login = (password: string) => t.app.inject({ method: "POST", url: "/auth/login", payload: { email, password } });
  const reset = (code: string, password = "new-pass") =>
    t.app.inject({ method: "POST", url: "/auth/reset-password", payload: { email, code, password } });
  return { ...t, codeFromMail, login, reset };
}

describe("password reset", () => {
  it("sends a code and lets the player choose a new password", async () => {
    const t = await setup();
    const res = await t.app.inject({ method: "POST", url: "/auth/forgot-password", payload: { email: "RESET@example.com" } });
    expect(res.statusCode).toBe(202);
    expect((t.mailer as MemoryMailer).sent).toHaveLength(1);
    expect((t.mailer as MemoryMailer).sent[0]!.to).toBe(email);

    expect((await t.reset(t.codeFromMail())).statusCode).toBe(200);
    expect((await t.login("new-pass")).statusCode).toBe(200);
    expect((await t.login("old-pass")).statusCode).toBe(401);
    // The stored password keeps the site's Django format.
    expect(t.users.users[0]!.passwordHash.startsWith("pbkdf2_sha256$")).toBe(true);
  });

  it("answers the same for an address with no account and sends nothing", async () => {
    const t = await setup();
    const res = await t.app.inject({ method: "POST", url: "/auth/forgot-password", payload: { email: "nobody@example.com" } });
    expect(res.statusCode).toBe(202);
    expect((t.mailer as MemoryMailer).sent).toHaveLength(0);
  });

  it("refuses a wrong code and a code that was already used", async () => {
    const t = await setup();
    await t.app.inject({ method: "POST", url: "/auth/forgot-password", payload: { email } });
    const code = t.codeFromMail();
    const wrong = code === "000000" ? "000001" : "000000";
    const bad = await t.reset(wrong);
    expect(bad.statusCode).toBe(400);
    expect(bad.json().error).toBe("INVALID_CODE");
    expect((await t.reset(code)).statusCode).toBe(200);
    expect((await t.reset(code, "another-pass")).statusCode).toBe(400);
  });

  it("locks the code after too many wrong tries", async () => {
    const t = await setup();
    await t.app.inject({ method: "POST", url: "/auth/forgot-password", payload: { email } });
    const code = t.codeFromMail();
    const wrong = code === "123456" ? "654321" : "123456";
    for (let i = 0; i < 5; i++) expect((await t.reset(wrong)).statusCode).toBe(400);
    expect((await t.reset(code)).statusCode).toBe(400);
  });

  it("only the newest code works", async () => {
    const t = await setup();
    await t.app.inject({ method: "POST", url: "/auth/forgot-password", payload: { email } });
    const first = t.codeFromMail();
    await t.app.inject({ method: "POST", url: "/auth/forgot-password", payload: { email } });
    const second = t.codeFromMail();
    if (first !== second) expect((await t.reset(first)).statusCode).toBe(400);
    expect((await t.reset(second)).statusCode).toBe(200);
  });

  it("expires the code after 30 minutes", async () => {
    let now = Date.now();
    const t = await setup({ clock: () => now });
    await t.app.inject({ method: "POST", url: "/auth/forgot-password", payload: { email } });
    now += 31 * 60_000;
    expect((await t.reset(t.codeFromMail())).statusCode).toBe(400);
  });

  it("says when e-mail is not set up on the server", async () => {
    const t = await setup({ mailer: new DisabledMailer() });
    const res = await t.app.inject({ method: "POST", url: "/auth/forgot-password", payload: { email } });
    expect(res.statusCode).toBe(503);
    expect(res.json().error).toBe("MAIL_NOT_CONFIGURED");
  });

  it("checks the code format and the new password length", async () => {
    const t = await setup();
    expect((await t.reset("12ab56")).statusCode).toBe(400);
    expect((await t.reset("123456", "123")).statusCode).toBe(400);
  });
});
