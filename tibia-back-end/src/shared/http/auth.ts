import type { FastifyReply, FastifyRequest } from "fastify";
import { z } from "zod";
import type { SessionClaims } from "../../modules/auth/auth.service.js";
import { UnauthorizedError } from "../errors.js";
import { addressId, gameKey } from "./fields.js";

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
    checkSession(claims: SessionClaims, address: string): Promise<void>;
    /** The network a request came from (clientAddress). */
    addressOf(request: FastifyRequest): string;
  }
}

/** preHandler for routes that need a signed-in user. */
export async function requireAuth(request: FastifyRequest, _reply: FastifyReply): Promise<void> {
  try {
    await request.jwtVerify();
  } catch {
    throw new UnauthorizedError("Missing or invalid token");
  }
  await request.server.checkSession(request.user, request.server.addressOf(request));
}

/** The signed-in account and the character of a /players/:id route; the service checks that one owns the other. */
export function ownCharacter(request: FastifyRequest): [accountId: number, playerId: number] {
  return [currentUser(request).accountId, idInAddress(request, "id")];
}

/** The id at `:name` of the route. */
export function idInAddress(request: FastifyRequest, name: string): number {
  return z.object({ [name]: addressId }).parse(request.params)[name]!;
}

/** The game key at `:name` of the route. */
export function keyInAddress(request: FastifyRequest, name: string): string {
  return z.object({ [name]: gameKey }).parse(request.params)[name]!;
}

export function currentUser(request: FastifyRequest): AuthUser {
  return { userId: Number(request.user.sub), accountId: request.user.accountId };
}
