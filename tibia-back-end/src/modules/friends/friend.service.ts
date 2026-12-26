import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, NotFoundError } from "../../shared/errors.js";
import { DAY_MS } from "../../shared/game-day.js";
import { cleanLine } from "../../shared/text.js";
import type { PlayerService } from "../players/player.service.js";
import type { FriendRepository } from "./friend.repository.js";

export const FRIEND_RULES = {
  mostFriends: 50,
  /** Requests sent and not answered yet. */
  mostSent: 20,
  messageLength: 200,
  messagesShown: 40,
  messagesPerDay: 200,
} as const;

/** Friends of each character and the messages between them; only friends write to each other. */
export class FriendService {
  /** Whether a character is in the online world now; the world answers. */
  isOnline: (playerId: number) => boolean = () => false;
  /** Told when something new waits for a character: a request, an answer or a message. */
  onNews: (playerId: number) => void = () => {};

  constructor(
    private readonly friends: FriendRepository,
    private readonly players: PlayerService,
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
  ) {}

  async list(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.listOf(playerId);
  }

  /** How many requests and messages wait for this character (ownership already checked). */
  async waitingFor(playerId: number) {
    const known = await this.friends.list(playerId);
    return { waiting: known.reduce((sum, f) => sum + f.unread + (f.status === "received" ? 1 : 0), 0) };
  }

  /** Asks someone to be friends; if they had asked first, they already are. */
  async ask(accountId: number, playerId: number, name: string) {
    await this.players.getOwned(accountId, playerId);
    const other = await this.friends.findByName(name);
    if (other === null) throw new NotFoundError("Character", "CHARACTER_NOT_FOUND");
    if (other === playerId) throw new AppError("That is you", 422, "FRIEND_SELF");
    return this.change(playerId, other, async () => {
      const known = await this.friends.list(playerId);
      const before = known.find((f) => f.playerId === other)?.status;
      if (before === "friend" || before === "sent") throw new AppError("Already a friend or asked", 409, "FRIEND_KNOWN");
      if (before === "received") return this.befriend(other, playerId);
      if (known.filter((f) => f.status === "sent").length >= FRIEND_RULES.mostSent) {
        throw new AppError("Too many requests waiting for an answer", 422, "TOO_MANY_FRIEND_REQUESTS");
      }
      await this.friends.ask(playerId, other, new Date(this.now()));
    });
  }

  async accept(accountId: number, playerId: number, other: number) {
    await this.players.getOwned(accountId, playerId);
    return this.change(playerId, other, () => this.befriend(other, playerId));
  }

  /** Ends a friendship, refuses a request or takes one back. */
  async remove(accountId: number, playerId: number, other: number) {
    await this.players.getOwned(accountId, playerId);
    return this.change(playerId, other, async () => {
      if (!(await this.friends.remove(playerId, other))) throw notFriends();
    });
  }

  /** The conversation with a friend; reading it marks it as read. */
  async conversation(accountId: number, playerId: number, other: number) {
    await this.players.getOwned(accountId, playerId);
    if (!(await this.friends.areFriends(playerId, other))) throw notFriends();
    const messages = await this.friends.messages(playerId, other, FRIEND_RULES.messagesShown);
    await this.friends.markRead(playerId, other);
    return { maxLength: FRIEND_RULES.messageLength, messages: messages.map((m) => ({ ...m, at: m.at.toISOString() })) };
  }

  async write(accountId: number, playerId: number, other: number, text: string) {
    await this.players.getOwned(accountId, playerId);
    const clean = cleanLine(text, FRIEND_RULES.messageLength);
    if (!clean) throw new AppError("The message is empty", 422, "EMPTY_MESSAGE");
    if (!(await this.friends.areFriends(playerId, other))) throw notFriends();
    if (await this.friends.countSentSince(playerId, new Date(this.now() - DAY_MS)) >= FRIEND_RULES.messagesPerDay) {
      throw new AppError("Too many messages today", 429, "MESSAGE_LIMIT");
    }
    await this.friends.send(playerId, other, clean, new Date(this.now()));
    this.onNews(other);
    return this.conversation(accountId, playerId, other);
  }

  /** Changes what two characters are to each other, tells the other one and answers with the new list. */
  private async change(playerId: number, other: number, work: () => Promise<void>) {
    await this.uow.run(async () => {
      // Always in the same order, so two who ask each other at once never lock one another.
      for (const id of [playerId, other].sort((a, b) => a - b)) await this.players.lock(id);
      await work();
      this.uow.afterwards(() => this.onNews(other));
    });
    return this.listOf(playerId);
  }

  private async befriend(from: number, to: number) {
    for (const id of [from, to]) {
      const friends = (await this.friends.list(id)).filter((f) => f.status === "friend");
      if (friends.length >= FRIEND_RULES.mostFriends) throw new AppError("One of the two has no room for more friends", 422, "TOO_MANY_FRIENDS");
    }
    if (!(await this.friends.accept(from, to))) throw new NotFoundError("Request", "REQUEST_NOT_FOUND");
  }

  private async listOf(playerId: number) {
    const known = await this.friends.list(playerId);
    return {
      mostFriends: FRIEND_RULES.mostFriends,
      // Only a friend may know who is playing now.
      friends: known.map((f) => ({ ...f, online: f.status === "friend" && this.isOnline(f.playerId) })),
    };
  }
}

const notFriends = () => new AppError("You are not friends", 409, "NOT_FRIENDS");
