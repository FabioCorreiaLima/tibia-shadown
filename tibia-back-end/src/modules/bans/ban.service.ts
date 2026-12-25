import { AppError, ForbiddenError, NotFoundError } from "../../shared/errors.js";
import { DAY_MS } from "../../shared/game-day.js";
import { consoleLog, type Log } from "../../shared/log.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import type { SessionGuard } from "../auth/session-guard.js";
import type { BanRepository } from "./ban.repository.js";

export const BAN_RULES = {
  longestDays: 3650,
  /**
   * A network is closed for at most this long, whatever the ban of the account:
   * phone companies share one address among many homes and hand it to someone else later.
   */
  addressDays: 30,
  /** How long the closed networks are kept before they are read again. */
  rereadMs: 30_000,
} as const;

interface BanOrder {
  characterName: string;
  days: number;
  reason: string;
  /** Close the network it last played from too. */
  closeAddress: boolean;
}

/** Who is asking: the login of a GM and the network they are on. */
export interface BanAuthor {
  userId: number;
  address: string;
}

/** Bans by account and by network. Only a GM bans, lifts and sees them. */
export class BanService {
  /** Told of each ban, so who is online leaves at once. */
  onBan: (accountId: number) => void = () => {};
  private readonly closed: TtlCache<Set<string>>;
  /** The last ones read, for when the database doesn't answer. */
  private lastClosed = new Set<string>();

  constructor(
    private readonly bans: BanRepository,
    private readonly sessions: SessionGuard,
    private readonly now: () => number = Date.now,
    private readonly log: Log = consoleLog,
  ) {
    this.closed = new TtlCache(BAN_RULES.rereadMs, now);
  }

  /** Throws when this network is closed. A read that fails doesn't take the game down. */
  async assertOpen(address: string): Promise<void> {
    try {
      this.lastClosed = await this.closed.get("all", async () => new Set(await this.bans.closedAddresses(new Date(this.now()))));
    } catch (err) {
      this.log.error({ err }, "closed networks not read");
    }
    if (this.lastClosed.has(address)) throw new ForbiddenError("This network is banned", "ADDRESS_BANNED");
  }

  async list(author: BanAuthor) {
    await this.sessions.assertGm(author.userId);
    return this.bans.listActive(new Date(this.now()));
  }

  async ban(author: BanAuthor, order: BanOrder) {
    await this.sessions.assertGm(author.userId);
    const target = await this.bans.findTarget(order.characterName);
    if (!target) throw new NotFoundError("Character", "CHARACTER_NOT_FOUND");
    if (target.isGm) throw new ForbiddenError("A GM can't be banned", "GM_NOT_BANNABLE");
    const address = order.closeAddress ? target.lastAddress : null;
    if (order.closeAddress && !address) throw new AppError("No known network for this account", 422, "ADDRESS_UNKNOWN");
    // It would lock the GM out as well.
    if (address === author.address) throw new AppError("This account plays from your own network", 422, "ADDRESS_IS_YOURS");
    const after = (days: number) => new Date(this.now() + days * DAY_MS);
    const until = after(order.days);
    const addressUntil = address ? after(Math.min(order.days, BAN_RULES.addressDays)) : null;
    await this.bans.ban(target.userId, { until, reason: order.reason, address, addressUntil });
    this.applied(target.userId);
    this.onBan(target.accountId);
    return { userId: target.userId, characterName: target.characterName, until, addressUntil };
  }

  async lift(author: BanAuthor, userId: number) {
    await this.sessions.assertGm(author.userId);
    if (!(await this.bans.lift(userId))) throw new NotFoundError("Ban", "BAN_NOT_FOUND");
    this.applied(userId);
  }

  private applied(userId: number) {
    this.sessions.forget(userId);
    this.closed.clear();
  }
}
