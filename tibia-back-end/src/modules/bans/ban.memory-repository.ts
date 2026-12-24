import type { InMemoryUserRepository } from "../auth/user.memory-repository.js";
import type { InMemoryPlayerRepository } from "../players/player.memory-repository.js";
import type { ActiveBan, BanRepository, BanTarget, NewBan } from "./ban.repository.js";

/** In-memory version for tests, on top of the logins and characters in memory. */
export class InMemoryBanRepository implements BanRepository {
  constructor(private readonly users: InMemoryUserRepository, private readonly players: InMemoryPlayerRepository) {}

  async findTarget(characterName: string): Promise<BanTarget | null> {
    const player = this.players.players.find((p) => p.name.toLowerCase() === characterName.toLowerCase());
    const user = this.users.users.find((u) => player && u.accountId === player.accountId);
    if (!player || !user) return null;
    return {
      userId: user.id, accountId: player.accountId, characterName: player.name,
      isGm: this.players.gmAccounts.has(player.accountId), lastAddress: user.lastAddress,
    };
  }

  async ban(userId: number, ban: NewBan) {
    const user = this.users.users.find((u) => u.id === userId)!;
    Object.assign(user, { banUntil: ban.until, banReason: ban.reason });
    this.users.closedAddresses.set(userId, { address: ban.address, until: ban.addressUntil });
  }

  async lift(userId: number) {
    const user = this.users.users.find((u) => u.id === userId);
    if (!user?.banUntil) return false;
    Object.assign(user, { banUntil: null, banReason: null });
    this.users.closedAddresses.delete(userId);
    return true;
  }

  async listActive(now: Date): Promise<ActiveBan[]> {
    return this.users.users.filter((u) => u.banUntil && u.banUntil > now).map((u) => {
      const until = this.users.closedAddresses.get(u.id)?.until;
      return {
        userId: u.id, characters: this.players.players.filter((p) => p.accountId === u.accountId).map((p) => p.name),
        until: u.banUntil!, reason: u.banReason, addressUntil: until && until > now ? until : null,
      };
    });
  }

  async closedAddresses(now: Date) {
    return [...this.users.closedAddresses.values()].flatMap((c) => (c.address && c.until && c.until > now ? [c.address] : []));
  }
}
