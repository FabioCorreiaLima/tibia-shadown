/** A Pix charge as the payment company made it. */
export interface PixCharge {
  paymentId: string;
  /** "Pix copia e cola". */
  code: string;
  /** The QR code, a PNG in base64. */
  qrCode: string;
}

/** Where a charge is now: waiting, paid, never to be paid, or paid and given back. */
export type ChargeState = "pending" | "paid" | "expired" | "refunded";

export interface PixRequest {
  /** Names the order; the same one never makes two charges. */
  ref: string;
  cents: number;
  minutes: number;
  payerEmail: string;
  description: string;
}

/** The company that takes the money. */
export interface PaymentGateway {
  /** False when no key is set up; the shop stays closed. */
  readonly configured: boolean;
  createPix(request: PixRequest): Promise<PixCharge>;
  /** Asks the company itself. `cents` is what was paid. */
  chargeOf(paymentId: string): Promise<{ state: ChargeState; cents: number }>;
  /** Whether a notice about this payment really came from the company. */
  isGenuine(notice: PaymentNotice): boolean;
}

export interface PaymentNotice {
  paymentId: string;
  signature: string;
  requestId: string;
}

/** While there is no key. */
export class ClosedGateway implements PaymentGateway {
  readonly configured = false;
  async createPix(): Promise<PixCharge> {
    throw new Error("Payments are not configured");
  }
  async chargeOf(): Promise<{ state: ChargeState; cents: number }> {
    throw new Error("Payments are not configured");
  }
  isGenuine() {
    return false;
  }
}
