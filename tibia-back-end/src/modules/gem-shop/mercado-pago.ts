import { createHmac, timingSafeEqual } from "node:crypto";
import { z } from "zod";
import { ClosedGateway, type ChargeState, type PaymentGateway, type PaymentNotice, type PixRequest } from "./payment-gateway.js";

const API = "https://api.mercadopago.com/v1/orders";
const TIMEOUT_MS = 10_000;

/** The fields of an order the game uses; Mercado Pago sends many more. */
const order = z.object({
  id: z.string().min(1),
  status: z.string(),
  total_paid_amount: z.string().optional(),
  transactions: z.object({
    payments: z.array(z.object({
      payment_method: z.object({ qr_code: z.string().optional(), qr_code_base64: z.string().optional() }).optional(),
    })).optional(),
  }).optional(),
});

const STATES: Record<string, ChargeState> = {
  processed: "paid",
  refunded: "refunded", charged_back: "refunded",
  expired: "expired", canceled: "expired", cancelled: "expired", failed: "expired",
};

/** Pix through the Orders API of Mercado Pago. */
export class MercadoPagoGateway implements PaymentGateway {
  readonly configured = true;

  constructor(
    private readonly token: string,
    private readonly webhookSecret: string | undefined,
    private readonly http: typeof fetch = fetch,
  ) {}

  async createPix({ ref, cents, minutes, payerEmail, description }: PixRequest) {
    const amount = (cents / 100).toFixed(2);
    const made = await this.ask(API, {
      method: "POST",
      // With the same key a repeated request answers with the first charge.
      headers: { "Content-Type": "application/json", "X-Idempotency-Key": ref },
      body: JSON.stringify({
        type: "online", processing_mode: "automatic", external_reference: ref, description, total_amount: amount,
        payer: { email: payerEmail },
        transactions: { payments: [{ amount, payment_method: { id: "pix", type: "bank_transfer" }, expiration_time: `PT${minutes}M` }] },
      }),
    });
    const { qr_code: code, qr_code_base64: qrCode } = made.transactions?.payments?.[0]?.payment_method ?? {};
    if (!code || !qrCode) throw new Error(`Mercado Pago made no Pix code (order ${made.status})`);
    return { paymentId: made.id, code, qrCode };
  }

  async chargeOf(paymentId: string) {
    const found = await this.ask(`${API}/${encodeURIComponent(paymentId)}`);
    return { state: STATES[found.status] ?? "pending" as const, cents: Math.round(Number(found.total_paid_amount ?? 0) * 100) };
  }

  /** The signature covers the id, the request and the time, as in Mercado Pago's own SDK. */
  isGenuine({ paymentId, signature, requestId }: PaymentNotice) {
    if (!this.webhookSecret) return false;
    const parts = new Map(signature.split(",").map((part) => part.split("=", 2).map((s) => s.trim()) as [string, string]));
    const said = Buffer.from(parts.get("v1") ?? "", "hex");
    const signed = `id:${paymentId.toLowerCase()};${requestId ? `request-id:${requestId};` : ""}ts:${parts.get("ts") ?? ""};`;
    const right = createHmac("sha256", this.webhookSecret).update(signed).digest();
    return said.length === right.length && timingSafeEqual(said, right);
  }

  private async ask(url: string, init: RequestInit = {}) {
    const res = await this.http(url, {
      ...init, headers: { ...init.headers, Authorization: `Bearer ${this.token}` }, signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    // The answer is not logged: it can echo the payer's e-mail.
    if (!res.ok) throw new Error(`Mercado Pago answered ${res.status}`);
    return order.parse(await res.json());
  }
}

export function paymentsFromEnv(env: { MERCADO_PAGO_ACCESS_TOKEN?: string; MERCADO_PAGO_WEBHOOK_SECRET?: string }): PaymentGateway {
  return env.MERCADO_PAGO_ACCESS_TOKEN
    ? new MercadoPagoGateway(env.MERCADO_PAGO_ACCESS_TOKEN, env.MERCADO_PAGO_WEBHOOK_SECRET)
    : new ClosedGateway();
}
