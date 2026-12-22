import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { BankService } from "./bank.service.js";

const amountBody = z.object({ amount: z.number().int().min(1).max(1_000_000_000_000) });

export async function bankRoutes(app: FastifyInstance, opts: { bank: BankService }) {
  app.get("/players/:id/bank", { preHandler: requireAuth }, async (request) =>
    opts.bank.status(...ownCharacter(request)));

  app.post("/players/:id/bank/deposit", { preHandler: requireAuth }, async (request) => {
    const { amount } = amountBody.parse(request.body);
    return opts.bank.deposit(...ownCharacter(request), amount);
  });

  app.post("/players/:id/bank/withdraw", { preHandler: requireAuth }, async (request) => {
    const { amount } = amountBody.parse(request.body);
    return opts.bank.withdraw(...ownCharacter(request), amount);
  });
}
