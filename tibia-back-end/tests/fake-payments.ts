import type { ChargeState, PaymentGateway, PaymentNotice, PixRequest } from "../src/modules/gem-shop/payment-gateway.js";

/** A payment company in memory: a test says what happened to each charge. */
export class FakePayments implements PaymentGateway {
  configured = true;
  isOut = false;
  readonly asked: PixRequest[] = [];
  private readonly charges = new Map<string, { state: ChargeState; cents: number }>();

  async createPix(request: PixRequest) {
    if (this.isOut) throw new Error("out");
    // As the real one, a repeated name answers with the first charge, after a moment.
    await new Promise((done) => setTimeout(done, 20));
    let place = this.asked.findIndex((r) => r.ref === request.ref);
    if (place < 0) {
      place = this.asked.push(request) - 1;
      this.charges.set(`ORD${place + 1}`, { state: "pending", cents: 0 });
    }
    const paymentId = `ORD${place + 1}`;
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
