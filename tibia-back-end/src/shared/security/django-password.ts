import { pbkdf2, randomBytes, timingSafeEqual } from "node:crypto";
import { promisify } from "node:util";

const pbkdf2Async = promisify(pbkdf2);

/** Iterations used for new hashes; matches recent Django releases. */
export const DEFAULT_ITERATIONS = 1_000_000;

/**
 * The accounts table was created by Django, so passwords are stored as
 * "pbkdf2_sha256$<iterations>$<salt>$<base64 hash>". This hasher reads and
 * writes that same format, so the site and the game share the same logins.
 */
export interface PasswordHasher {
  hash(plain: string): Promise<string>;
  verify(plain: string, encoded: string): Promise<boolean>;
}

export class DjangoPasswordHasher implements PasswordHasher {
  constructor(private readonly iterations = DEFAULT_ITERATIONS) {}

  async hash(plain: string): Promise<string> {
    const salt = randomBytes(16).toString("base64url").slice(0, 22);
    const digest = await pbkdf2Async(plain, salt, this.iterations, 32, "sha256");
    return `pbkdf2_sha256$${this.iterations}$${salt}$${digest.toString("base64")}`;
  }

  async verify(plain: string, encoded: string): Promise<boolean> {
    const parts = encoded.split("$");
    if (parts.length !== 4 || parts[0] !== "pbkdf2_sha256") return false;
    const iterations = Number(parts[1]);
    const salt = parts[2] ?? "";
    const expected = Buffer.from(parts[3] ?? "", "base64");
    if (!Number.isInteger(iterations) || iterations <= 0 || expected.length === 0) return false;
    const actual = await pbkdf2Async(plain, salt, iterations, expected.length, "sha256");
    return actual.length === expected.length && timingSafeEqual(actual, expected);
  }
}
