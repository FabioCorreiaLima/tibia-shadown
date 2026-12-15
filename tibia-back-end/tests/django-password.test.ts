import { describe, expect, it } from "vitest";
import { DjangoPasswordHasher } from "../src/shared/security/django-password.js";

describe("DjangoPasswordHasher", () => {
  const hasher = new DjangoPasswordHasher(1_000);

  it("accepts a hash in the format Django writes", async () => {
    const fromDjango = "pbkdf2_sha256$1000$AbCdEfGh12345678$CR/rawbFjD2iEMAR7hQ+sWZ7G0uWCmseMdodq+8aBIU=";
    expect(await hasher.verify("segredo123", fromDjango)).toBe(true);
    expect(await hasher.verify("outra", fromDjango)).toBe(false);
  });

  it("writes hashes it can read back", async () => {
    const encoded = await hasher.hash("minhaSenha");
    expect(encoded.startsWith("pbkdf2_sha256$1000$")).toBe(true);
    expect(await hasher.verify("minhaSenha", encoded)).toBe(true);
  });

  it("rejects other formats", async () => {
    expect(await hasher.verify("x", "bcrypt$abc")).toBe(false);
    expect(await hasher.verify("x", "")).toBe(false);
  });
});
