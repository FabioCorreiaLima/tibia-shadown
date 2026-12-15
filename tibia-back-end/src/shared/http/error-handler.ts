import type { FastifyError, FastifyReply, FastifyRequest } from "fastify";
import { ZodError } from "zod";
import { AppError } from "../errors.js";

export function errorHandler(error: FastifyError | Error, request: FastifyRequest, reply: FastifyReply) {
  if (error instanceof AppError) {
    return reply.status(error.statusCode).send({ error: error.code, message: error.message });
  }
  if (error instanceof ZodError) {
    return reply.status(400).send({ error: "VALIDATION", message: "Invalid data", issues: error.issues });
  }
  const statusCode = (error as FastifyError).statusCode;
  if (statusCode && statusCode < 500) {
    return reply.status(statusCode).send({ error: "BAD_REQUEST", message: error.message });
  }
  request.log.error(error);
  return reply.status(500).send({ error: "INTERNAL", message: "Unexpected error" });
}
