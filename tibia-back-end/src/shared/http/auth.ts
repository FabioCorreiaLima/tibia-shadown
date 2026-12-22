import type { FastifyReply, FastifyRequest } from "fastify";
import type { SessionClaims } from "../../modules/auth/auth.service.js";
import { UnauthorizedError } from "../errors.js";
import { idParam } from "./pagination.js";

/** What the token carries about the signed-in user. */
export interface AuthUser {
  userId: number;
  accountId: number;
}

declare module "@fastify/jwt" {
  interface FastifyJWT {
    payload: SessionClaims;
    user: SessionClaims;
  }
}

declare module "fastify" {
  interface FastifyInstance {
    /** Throws unless the session a valid token names still stands (AuthService.assertSession). */
    checkSession(claims: SessionClaims): Promise<void>;
  }
}

/** preHandler for routes that need a signed-in user. */
export async function requireAuth(request: FastifyRequest, _reply: FastifyReply): Promise<void> {
  try {
    await request.jwtVerify();
  } catch {
    throw new UnauthorizedError("Missing or invalid token");
  }
  await request.server.checkSession(request.user);
}

/** The signed-in account and the character of a /players/:id route; the service checks that one owns the other. */
export function ownCharacter(request: FastifyRequest): [accountId: number, playerId: number] {
  return [currentUser(request).accountId, idParam.parse(request.params).id];
}

export function currentUser(request: FastifyRequest): AuthUser {
  return { userId: Number(request.user.sub), accountId: request.user.accountId };
}
