import { createHash } from "node:crypto";
import { ForbiddenError } from "../../shared/errors.js";
import type { Session, UserRecord } from "./auth.types.js";

/** What a login token carries. */
export interface SessionClaims {
  sub: string;
  accountId: number;
  /** Changes with the password, so a new password ends every older login. */
  pwd: string;
  /** When the token was signed, in seconds; the JWT library writes it. */
  iat?: number;
}

/** A login that just worked, with what its token has to carry. */
export interface SignedIn {
  session: Session;
  claims: SessionClaims;
}

/** Throws unless this user is active, not banned and has a game account. */
export function assertCanPlay(user: UserRecord, now: number): void {
  if (!user.isActive) throw new ForbiddenError("This account is disabled");
  if (user.banUntil && user.banUntil.getTime() > now) {
    throw new ForbiddenError(`Banned until ${user.banUntil.toISOString()}${user.banReason ? `: ${user.banReason}` : ""}`, "BANNED");
  }
  if (user.accountId === null) throw new ForbiddenError("This login has no game account");
}

export function signedIn(session: Session, passwordHash: string): SignedIn {
  return { session, claims: { sub: String(session.userId), accountId: session.accountId, pwd: passwordMark(passwordHash) } };
}

/** What a token keeps of the password: enough to tell that it changed, not what it is. */
export function passwordMark(passwordHash: string): string {
  return createHash("sha256").update(passwordHash).digest("base64url").slice(0, 16);
}
