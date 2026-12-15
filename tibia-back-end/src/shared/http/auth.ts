import type { FastifyReply, FastifyRequest } from "fastify";
import { UnauthorizedError } from "../errors.js";

/** What the token carries about the signed-in user. */
export interface AuthUser {
  userId: number;
  accountId: number;
}

declare module "@fastify/jwt" {
  interface FastifyJWT {
    payload: { sub: string; accountId: number };
    user: { sub: string; accountId: number };
  }
}

/** preHandler for routes that need a signed-in user. */
export async function requireAuth(request: FastifyRequest, _reply: FastifyReply): Promise<void> {
  try {
    await request.jwtVerify();
  } catch {
    throw new UnauthorizedError("Missing or invalid token");
  }
}

export function currentUser(request: FastifyRequest): AuthUser {
  return { userId: Number(request.user.sub), accountId: request.user.accountId };
}
