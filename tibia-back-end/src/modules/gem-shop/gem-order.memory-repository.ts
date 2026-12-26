import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { GemOrder, GemOrderRepository, OrderStatus } from "./gem-order.repository.js";
import type { PixCharge } from "./payment-gateway.js";

/** In-memory version for tests. */
export class InMemoryGemOrderRepository implements GemOrderRepository, Snapshottable {
  private readonly orders = new Map<number, GemOrder>();

  snapshot() {
    return snapshotOf(this.orders);
  }

  async create(order: Pick<GemOrder, "playerId" | "pack" | "gems" | "cents" | "createdAt">) {
    const id = this.orders.size + 1;
    this.orders.set(id, { ...order, id, status: "pending", charge: null });
    return id;
  }

  async setCharge(orderId: number, charge: PixCharge) {
    this.orders.set(orderId, { ...this.orders.get(orderId)!, charge });
  }

  async move(orderId: number, from: OrderStatus[], to: OrderStatus) {
    const order = this.orders.get(orderId);
    if (!order || !from.includes(order.status)) return false;
    this.orders.set(orderId, { ...order, status: to });
    return true;
  }

  async find(orderId: number) {
    return this.orders.get(orderId) ?? null;
  }

  async findByPayment(paymentId: string) {
    return [...this.orders.values()].find((o) => o.charge?.paymentId === paymentId) ?? null;
  }

  async since(playerId: number, from: Date) {
    return [...this.orders.values()].filter((o) => o.playerId === playerId && o.createdAt >= from).reverse();
  }
}
