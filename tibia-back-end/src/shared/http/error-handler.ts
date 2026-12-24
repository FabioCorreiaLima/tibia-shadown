import type { FastifyError, FastifyReply, FastifyRequest } from "fastify";
import { ZodError } from "zod";
import { AppError, emailTaken, nameTaken } from "../errors.js";

const DATABASE_ERRORS: Record<string, { status: number; code: string; message: string }> = {
  // unique_violation and foreign_key_violation
  "23505": { status: 409, code: "CONFLICT", message: "This already exists" },
  // A character text can't hold (a zero byte), in a text and inside a JSON
  "22021": { status: 400, code: "VALIDATION", message: "Invalid data" },
  "22P05": { status: 400, code: "VALIDATION", message: "Invalid data" },
  "23503": { status: 422, code: "UNKNOWN_REFERENCE", message: "Something this names does not exist" },
};

/** What Fastify refuses by itself, before a route runs. */
const REFUSED: Record<number, string> = { 413: "PAYLOAD_TOO_LARGE", 429: "TOO_MANY_ATTEMPTS" };

/** Two sign-ups at the same instant both find the name free; the table's unique index lets one in and names what repeated. */
function takenBy(error: { code?: string; table?: string; constraint?: string }): AppError | null {
  if (error.code !== "23505") return null;
  if (error.table === "home_customuser" && error.constraint?.includes("email")) return emailTaken();
  if (error.table === "home_player" && error.constraint?.includes("name")) return nameTaken();
  return null;
}

/** An address the API doesn't have, in the same shape as every other refusal. */
export function unknownAddress(_request: FastifyRequest, reply: FastifyReply) {
  return reply.status(404).send({ error: "NOT_FOUND", message: "Not found" });
}

export function errorHandler(raw: FastifyError | Error, request: FastifyRequest, reply: FastifyReply) {
  const error = takenBy(raw as { code?: string }) ?? raw;
  // Even on a route whose answers a browser may keep.
  reply.header("cache-control", "no-store");
  if (error instanceof AppError) {
    return reply.status(error.statusCode).send({ error: error.code, message: error.message });
  }
  if (error instanceof ZodError) {
    return reply.status(400).send({ error: "VALIDATION", message: "Invalid data", issues: error.issues.map(({ path, message }) => ({ path, message })) });
  }
  const statusCode = (error as FastifyError).statusCode;
  if (statusCode && statusCode < 500) {
    return reply.status(statusCode).send({ error: REFUSED[statusCode] ?? "BAD_REQUEST", message: error.message });
  }
  // Two requests at once can both pass a check and only one be saved: the database's own rules say which.
  const known = DATABASE_ERRORS[(error as { code?: string }).code ?? ""];
  if (known) {
    request.log.warn(error);
    return reply.status(known.status).send({ error: known.code, message: known.message });
  }
  request.log.error(error);
  return reply.status(500).send({ error: "INTERNAL", message: "Unexpected error" });
}
