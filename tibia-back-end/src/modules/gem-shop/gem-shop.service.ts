import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, NotFoundError } from "../../shared/errors.js";
import { DAY_MS } from "../../shared/game-day.js";
import { consoleLog, type Log } from "../../shared/log.js";
import type { UserRepository } from "../auth/user.repository.js";
import type { GemService } from "../gems/gem.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { GemOrder, GemOrderRepository } from "./gem-order.repository.js";
import { GEM_SHOP_RULES } from "./gem-shop-rules.js";
import type { PaymentGateway, PaymentNotice } from "./payment-gateway.js";

const MINUTE_MS = 60_000;

/**
 * Gems paid with Pix. The gems are given only after the payment company itself
 * says the charge was paid: a notice or the game asking only makes the server
 * look. Whoever looks first gives them, once.
 */
export class GemShopService {
  constructor(
    private readonly orders: GemOrderRepository,
    private readonly payments: PaymentGateway,
    private readonly users: Pick<UserRepository, "findById">,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
    private readonly log: Log = consoleLog,
  ) {}

  /** The packs and, if there is one, the order waiting to be paid. */
  async shop(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    // Who closed the game before the gems came finds them here.
    const waiting = this.payments.configured ? await this.settleAll(await this.today(playerId)) : undefined;
    return {
      open: this.payments.configured,
      packs: Object.entries(GEM_SHOP_RULES.packs).map(([key, pack]) => ({ key, ...pack })),
      waiting: waiting ? this.view(waiting) : null,
      gems: await this.gems.balanceOf(playerId),
    };
  }

  /** Opens an order, or gives back the one of the same pack that still waits. */
  async buy({ userId, accountId }: { userId: number; accountId: number }, playerId: number, packKey: string) {
    await this.players.getOwned(accountId, playerId);
    if (!this.payments.configured) throw new AppError("The gem shop is closed", 503, "GEM_SHOP_CLOSED");
    const pack = Object.hasOwn(GEM_SHOP_RULES.packs, packKey) ? GEM_SHOP_RULES.packs[packKey] : undefined;
    if (!pack) throw new NotFoundError("Gem pack", "GEM_PACK_NOT_FOUND");
    const user = await this.users.findById(userId);
    if (!user) throw new NotFoundError("Account");
    const order = await this.uow.run(async () => {
      await this.players.lockOwned(accountId, playerId);
      const today = await this.today(playerId);
      const waiting = today.find((o) => o.pack === packKey && this.canBePaid(o));
      if (waiting) return waiting;
      if (today.length >= GEM_SHOP_RULES.ordersPerDay) throw new AppError("Too many orders today", 429, "TOO_MANY_ORDERS");
      const id = await this.orders.create({ playerId, pack: packKey, gems: pack.gems, cents: pack.cents, createdAt: new Date(this.now()) });
      return (await this.orders.find(id))!;
    });
    // Two taps at once find the same order with no charge yet: both ask for it by the same name and get one.
    return { order: this.view(order.charge ? order : await this.charge(order, user.email, pack.title)) };
  }

  /** How an order is; asks the payment company while it waits. */
  async order(accountId: number, playerId: number, orderId: number) {
    await this.players.getOwned(accountId, playerId);
    const order = await this.orders.find(orderId);
    if (order?.playerId !== playerId) throw new NotFoundError("Order", "ORDER_NOT_FOUND");
    return { order: this.view(await this.settle(order)), gems: await this.gems.balanceOf(playerId) };
  }

  /** The payment company says something changed. It is only believed after asking it back. */
  async notice(notice: PaymentNotice) {
    if (!this.payments.isGenuine(notice)) throw new AppError("Unknown sender", 401, "UNAUTHORIZED");
    const order = await this.orders.findByPayment(notice.paymentId);
    if (order) await this.settle(order, true);
  }

  /** Outside any transaction: the payment company may take seconds. */
  private async charge(order: GemOrder, payerEmail: string, title: string): Promise<GemOrder> {
    try {
      const charge = await this.payments.createPix({
        ref: `sombraval-${order.id}-${order.createdAt.getTime()}`, cents: order.cents, minutes: GEM_SHOP_RULES.minutesToPay, payerEmail, description: `Sombraval: ${title}`,
      });
      await this.orders.setCharge(order.id, charge);
      return { ...order, charge };
    } catch (err) {
      const made = await this.orders.find(order.id);
      if (made?.charge) return made;
      this.log.error({ err, orderId: order.id }, "could not make a Pix charge");
      await this.orders.move(order.id, ["pending"], "failed", new Date(this.now()));
      throw new AppError("The payment company did not answer", 502, "PAYMENT_UNAVAILABLE");
    }
  }

  /** Brings an order up to date with the payment company and gives or takes the gems. */
  private async settle(order: GemOrder, evenDone = false): Promise<GemOrder> {
    if (!order.charge || (order.status !== "pending" && !evenDone)) return order;
    const { state, cents } = await this.payments.chargeOf(order.charge.paymentId);
    if (state === "pending" || state === order.status) return order;
    if (state === "paid" && cents < order.cents) {
      this.log.error({ orderId: order.id, cents }, "a Pix was paid with less than its price");
      return order;
    }
    await this.uow.run(async () => {
      await this.players.lock(order.playerId);
      const at = new Date(this.now());
      if (state === "paid") {
        if (await this.orders.move(order.id, ["pending", "expired", "failed"], "paid", at)) await this.gems.reward(order.playerId, order.gems, "purchase", `order:${order.id}`);
      } else if (state === "expired") {
        await this.orders.move(order.id, ["pending"], "expired", at);
      } else if (await this.orders.move(order.id, ["paid"], "refunded", at)) {
        await this.takeBack(order);
      } else {
        await this.orders.move(order.id, ["pending", "expired"], "refunded", at);
      }
    });
    return (await this.orders.find(order.id))!;
  }

  /** The money went back, so the gems do too: what is left of them. */
  private async takeBack({ id, playerId, gems }: GemOrder) {
    const left = Math.min(gems, await this.gems.balanceOf(playerId));
    if (left < gems) this.log.error({ orderId: id, missing: gems - left }, "a refunded order had its gems spent");
    if (left > 0) await this.gems.spend(playerId, left, "purchase_back", `order:${id}`, "A refund", { message: "Already taken back", code: "CONFLICT" });
  }

  /** Settles every order still waiting and returns the newest one that still is. */
  private async settleAll(orders: GemOrder[]) {
    let waiting: GemOrder | undefined;
    for (const order of orders.filter((o) => o.status === "pending" && o.charge)) {
      try {
        const now = await this.settle(order);
        if (this.isWaiting(now)) waiting ??= now;
      } catch (err) {
        // The shop still opens when the payment company is out.
        this.log.error({ err, orderId: order.id }, "could not check a Pix charge");
      }
    }
    return waiting;
  }

  private today(playerId: number) {
    return this.orders.since(playerId, new Date(this.now() - DAY_MS));
  }

  private isWaiting(order: GemOrder) {
    return this.canBePaid(order) && order.charge !== null;
  }

  private canBePaid(order: GemOrder) {
    return order.status === "pending" && this.expiry(order) > this.now();
  }

  private expiry(order: GemOrder) {
    return order.createdAt.getTime() + GEM_SHOP_RULES.minutesToPay * MINUTE_MS;
  }

  private view(order: GemOrder) {
    return {
      id: order.id, pack: order.pack, gems: order.gems, cents: order.cents, status: order.status,
      code: order.charge?.code ?? "", qrCode: order.charge?.qrCode ?? "", expiresAt: new Date(this.expiry(order)).toISOString(),
    };
  }
}
