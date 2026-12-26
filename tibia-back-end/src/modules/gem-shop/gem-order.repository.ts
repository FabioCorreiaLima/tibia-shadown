import type { ChargeState, PixCharge } from "./payment-gateway.js";

/** "failed": the payment company never made the charge. */
export type OrderStatus = ChargeState | "failed";

export interface GemOrder {
  id: number;
  playerId: number;
  pack: string;
  gems: number;
  cents: number;
  status: OrderStatus;
  createdAt: Date;
  /** Null until the payment company makes the charge. */
  charge: PixCharge | null;
}

/** The orders of gems in home_transaction, where the site already kept its payments. */
export interface GemOrderRepository {
  create(order: Pick<GemOrder, "playerId" | "pack" | "gems" | "cents" | "createdAt">): Promise<number>;
  setCharge(orderId: number, charge: PixCharge): Promise<void>;
  /** Changes the status only when it is one of `from`; false when it wasn't, so each change happens once. */
  move(orderId: number, from: OrderStatus[], to: OrderStatus, at: Date): Promise<boolean>;
  find(orderId: number): Promise<GemOrder | null>;
  findByPayment(paymentId: string): Promise<GemOrder | null>;
  /** The orders of a character since a moment, the newest first. */
  since(playerId: number, from: Date): Promise<GemOrder[]>;
}
