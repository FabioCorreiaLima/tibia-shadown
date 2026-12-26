import { createHmac } from "node:crypto";
import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { GEM_SHOP_RULES } from "../src/modules/gem-shop/gem-shop-rules.js";
import { MercadoPagoGateway } from "../src/modules/gem-shop/mercado-pago.js";
import { signUp } from "./sign-up.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const PRICE = GEM_SHOP_RULES.packs.small!.cents;

async function shop() {
  let now = Date.parse("2026-12-26T12:00:00Z");
  const built = await buildTestApp({ clock: () => now });
  ({ app } = built);
  const ana = await signUp(app, "Ana");
  const notice = (id: string, signature = "genuine") =>
    app.inject({ method: "POST", url: `/payments/mercado-pago?type=order&data.id=${id}`, headers: { "x-signature": signature }, payload: { any: "thing" } });
  return { ...built, ana, notice, wait: (minutes: number) => { now += minutes * 60_000; } };
}

describe("gem shop", () => {
  it("gives the gems once, whoever sees the payment first", async () => {
    const { ana, payments, notice } = await shop();
    const opened = await ana.call("GET", "/gem-shop");
    expect(opened.json()).toMatchObject({ open: true, waiting: null, gems: 30 });
    const bought = await ana.call("POST", "/gem-shop", { pack: "small" });
    expect([bought.statusCode, bought.json().order]).toMatchObject([201, { gems: 300, cents: PRICE, status: "pending", code: "pix-ORD1", expiresAt: "2026-12-26T12:30:00.000Z" }]);
    expect(payments.asked[0]).toMatchObject({ cents: PRICE, payerEmail: "ana@example.com" });
    const order = `/gem-shop/${bought.json().order.id}`;
    expect((await ana.call("GET", order)).json()).toMatchObject({ order: { status: "pending" }, gems: 30 });

    payments.set("ORD1", "paid", PRICE);
    const seen = await Promise.all([ana.call("GET", order), notice("ORD1"), notice("ORD1"), ana.call("GET", "/gem-shop")]);
    expect(seen.map((r) => r.statusCode)).toEqual([200, 200, 200, 200]);
    expect((await ana.call("GET", order)).json()).toMatchObject({ order: { status: "paid" }, gems: 330 });
  });

  it("does not believe a notice without its signature, nor one that says more than the company does", async () => {
    const { ana, payments, notice } = await shop();
    await ana.call("POST", "/gem-shop", { pack: "small" });
    expect((await notice("ORD1", "forged")).statusCode).toBe(401);
    expect((await notice("ORD1")).statusCode).toBe(200);
    expect((await notice("ORD99")).statusCode).toBe(200);
    payments.set("ORD1", "paid", 1);
    await notice("ORD1");
    expect((await ana.call("GET", "/gem-shop")).json().gems).toBe(30);
  });

  it("keeps the order that waits, opens another after it expires and pays a late one", async () => {
    const { ana, payments, notice, wait } = await shop();
    const first = (await ana.call("POST", "/gem-shop", { pack: "small" })).json().order;
    expect((await ana.call("POST", "/gem-shop", { pack: "small" })).json().order.id).toBe(first.id);
    expect((await ana.call("GET", "/gem-shop")).json().waiting.id).toBe(first.id);
    wait(31);
    payments.set("ORD1", "expired");
    expect((await ana.call("GET", "/gem-shop")).json().waiting).toBeNull();
    expect((await ana.call("POST", "/gem-shop", { pack: "small" })).json().order.id).not.toBe(first.id);
    payments.set("ORD1", "paid", PRICE);
    await notice("ORD1");
    expect((await ana.call("GET", "/gem-shop")).json().gems).toBe(330);
  });

  it("takes back what is left of refunded gems, once", async () => {
    const { ana, payments, notice, services } = await shop();
    await ana.call("POST", "/gem-shop", { pack: "small" });
    payments.set("ORD1", "paid", PRICE);
    await notice("ORD1");
    await services.gems.spend(ana.id, 100, "outfit", "x", "x", { message: "", code: "X" });
    payments.set("ORD1", "refunded", PRICE);
    await notice("ORD1");
    await notice("ORD1");
    expect((await ana.call("GET", "/gem-shop")).json().gems).toBe(0);
  });

  it("opens one order for two taps at once", async () => {
    const { ana, payments } = await shop();
    const taps = await Promise.all([1, 2, 3].map(() => ana.call("POST", "/gem-shop", { pack: "small" })));
    expect(new Set(taps.map((r) => r.json().order.id)).size).toBe(1);
    expect(payments.asked.length).toBe(1);
  });

  it("refuses what it can't sell", async () => {
    const { ana, payments } = await shop();
    const bia = await signUp(app, "Bia");
    expect((await ana.call("POST", "/gem-shop", { pack: "free" })).json().error).toBe("GEM_PACK_NOT_FOUND");
    const { id } = (await ana.call("POST", "/gem-shop", { pack: "small" })).json().order;
    expect((await bia.call("GET", `/gem-shop/${id}`)).json().error).toBe("ORDER_NOT_FOUND");
    payments.isOut = true;
    expect((await ana.call("POST", "/gem-shop", { pack: "large" })).json().error).toBe("PAYMENT_UNAVAILABLE");
    expect((await ana.call("GET", "/gem-shop")).statusCode).toBe(200);
    for (let i = 2; i < GEM_SHOP_RULES.ordersPerDay; i++) await ana.call("POST", "/gem-shop", { pack: "large" });
    expect((await ana.call("POST", "/gem-shop", { pack: "large" })).json().error).toBe("TOO_MANY_ORDERS");
    payments.configured = false;
    expect((await ana.call("GET", "/gem-shop")).json().open).toBe(false);
    expect((await bia.call("POST", "/gem-shop", { pack: "small" })).json().error).toBe("GEM_SHOP_CLOSED");
  });
});

describe("Mercado Pago", () => {
  const answer = (body: object, status = 200) => async () => new Response(JSON.stringify(body), { status });

  it("asks for a Pix and reads its code", async () => {
    let sent: { url: string; init: RequestInit } | undefined;
    const http = async (url: string, init: RequestInit) => {
      sent = { url, init };
      return answer({ id: "ORD01", status: "action_required", transactions: { payments: [{ payment_method: { qr_code: "code", qr_code_base64: "png" } }] } })();
    };
    const gateway = new MercadoPagoGateway("key", "secret", http as typeof fetch);
    expect(await gateway.createPix({ ref: "r1", cents: 990, minutes: 30, payerEmail: "a@example.com", description: "x" })).toEqual({ paymentId: "ORD01", code: "code", qrCode: "png" });
    expect(sent!.url).toBe("https://api.mercadopago.com/v1/orders");
    expect(sent!.init.headers).toMatchObject({ "X-Idempotency-Key": "r1", Authorization: "Bearer key" });
    expect(JSON.parse(String(sent!.init.body))).toMatchObject({ total_amount: "9.90", transactions: { payments: [{ amount: "9.90", expiration_time: "PT30M", payment_method: { id: "pix" } }] } });
  });

  it("knows a paid order from one that waits", async () => {
    const of = (body: object, status?: number) => new MercadoPagoGateway("key", "secret", answer(body, status) as typeof fetch).chargeOf("ORD01");
    expect(await of({ id: "ORD01", status: "action_required" })).toEqual({ state: "pending", cents: 0 });
    expect(await of({ id: "ORD01", status: "processed", total_paid_amount: "29.90" })).toEqual({ state: "paid", cents: 2990 });
    expect((await of({ id: "ORD01", status: "expired" })).state).toBe("expired");
    await expect(of({}, 500)).rejects.toThrow("500");
  });

  it("checks who signed a notice", () => {
    const gateway = new MercadoPagoGateway("key", "secret");
    const v1 = createHmac("sha256", "secret").update("id:ord01;request-id:abc;ts:1700;").digest("hex");
    const notice = { paymentId: "ORD01", requestId: "abc", signature: `ts=1700,v1=${v1}` };
    expect(gateway.isGenuine(notice)).toBe(true);
    expect(gateway.isGenuine({ ...notice, paymentId: "ORD02" })).toBe(false);
    expect(gateway.isGenuine({ ...notice, signature: "" })).toBe(false);
    expect(new MercadoPagoGateway("key", undefined).isGenuine(notice)).toBe(false);
  });
});
