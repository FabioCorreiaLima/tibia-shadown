import type { FeedbackKind, FeedbackRepository } from "./feedback.repository.js";

export class InMemoryFeedbackRepository implements FeedbackRepository {
  readonly sent: { playerId: number; kind: FeedbackKind; message: string; at: Date }[] = [];

  async add(playerId: number, kind: FeedbackKind, message: string, at: Date) {
    this.sent.push({ playerId, kind, message, at });
  }

  async countSince(playerId: number, since: Date) {
    return this.sent.filter((f) => f.playerId === playerId && f.at > since).length;
  }
}
