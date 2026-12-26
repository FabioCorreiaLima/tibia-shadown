import type { ChargeState, PaymentGateway, PaymentNotice, PixRequest } from "../src/modules/gem-shop/payment-gateway.js";

/** A payment company in memory: a test says what happened to each charge. */
export class FakePayments implements PaymentGateway {
  configured = true;
  isOut = false;
  readonly asked: PixRequest[] = [];
  private readonly charges = new Map<string, { state: ChargeState; cents: number }>();

  async createPix(request: PixRequest) {
    if (this.isOut) throw new Error("out");
    this.asked.push(request);
    const paymentId = `ORD${this.asked.length}`;
    this.charges.set(paymentId, { state: "pending", cents: 0 });
    return { paymentId, code: `pix-${paymentId}`, qrCode: "iVBORw0KGgo=" };
  }

  async chargeOf(paymentId: string) {
    if (this.isOut) throw new Error("out");
    return this.charges.get(paymentId)!;
  }

  isGenuine({ signature }: PaymentNotice) {
    return signature === "genuine";
  }

  set(paymentId: string, state: ChargeState, cents = 0) {
    this.charges.set(paymentId, { state, cents });
  }
}
