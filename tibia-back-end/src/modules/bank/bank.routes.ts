import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { BankService } from "./bank.service.js";

const amountBody = z.object({ amount: z.number().int().min(1).max(1_000_000_000_000) });

export async function bankRoutes(app: FastifyInstance, opts: { bank: BankService }) {
  app.get("/players/:id/bank", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.bank.status(currentUser(request).accountId, id);
  });

  app.post("/players/:id/bank/deposit", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { amount } = amountBody.parse(request.body);
    return opts.bank.deposit(currentUser(request).accountId, id, amount);
  });

  app.post("/players/:id/bank/withdraw", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { amount } = amountBody.parse(request.body);
    return opts.bank.withdraw(currentUser(request).accountId, id, amount);
  });
}
