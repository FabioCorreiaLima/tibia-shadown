import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { Player } from "../players/player.types.js";
import type { Friend, FriendRepository } from "./friend.repository.js";

interface Relation { from: number; to: number; accepted: boolean }
interface Message { id: number; from: number; to: number; text: string; at: Date; unread: boolean }

/** In-memory version for tests. */
export class InMemoryFriendRepository implements FriendRepository, Snapshottable {
  private readonly relations: Relation[] = [];
  private readonly log: Message[] = [];

  /** `players` is the list of the in-memory player repository. */
  constructor(private readonly players: Player[]) {}

  snapshot() {
    return snapshotOf(this.relations, this.log);
  }

  async findByName(name: string) {
    return this.players.find((p) => p.name.toLowerCase() === name.toLowerCase())?.id ?? null;
  }

  async list(playerId: number) {
    const known = this.relations.filter((r) => r.from === playerId || r.to === playerId).map((r): Friend => {
      const other = this.players.find((p) => p.id === (r.from === playerId ? r.to : r.from))!;
      return {
        playerId: other.id, name: other.name, level: other.level, vocation: other.vocationName,
        status: r.accepted ? "friend" : r.from === playerId ? "sent" : "received",
        unread: this.log.filter((m) => m.from === other.id && m.to === playerId && m.unread).length,
      };
    });
    const rank = (f: Friend) => (f.status === "friend" ? 0 : 1);
    return known.sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name));
  }

  async ask(from: number, to: number) {
    this.relations.push({ from, to, accepted: false });
  }

  async accept(from: number, to: number) {
    const asked = this.relations.find((r) => r.from === from && r.to === to && !r.accepted);
    if (asked) asked.accepted = true;
    return asked !== undefined;
  }

  async remove(a: number, b: number) {
    const place = this.relations.findIndex((r) => between(r, a, b));
    if (place >= 0) this.relations.splice(place, 1);
    return place >= 0;
  }

  async areFriends(a: number, b: number) {
    return this.relations.some((r) => r.accepted && between(r, a, b));
  }

  async messages(a: number, b: number, most: number) {
    return this.log.filter((m) => between(m, a, b)).slice(-most).map(({ id, from, text, at }) => ({ id, from, text, at }));
  }

  async send(from: number, to: number, text: string, at: Date) {
    this.log.push({ id: this.log.length + 1, from, to, text, at, unread: true });
  }

  async markRead(reader: number, from: number) {
    for (const m of this.log) if (m.to === reader && m.from === from) m.unread = false;
  }

  async countSentSince(playerId: number, since: Date) {
    return this.log.filter((m) => m.from === playerId && m.at > since).length;
  }
}

const between = (r: { from: number; to: number }, a: number, b: number) =>
  (r.from === a && r.to === b) || (r.from === b && r.to === a);
