/** What the message is about, as saved in home_feedback.feedback_type (10 letters at most). */
export const FEEDBACK_KINDS = ["suggestion", "bug", "praise"] as const;
export type FeedbackKind = (typeof FEEDBACK_KINDS)[number];

/** What players write to the makers of the game (home_feedback). */
export interface FeedbackRepository {
  /** Saves it with the e-mail of the account, so it can be answered. */
  add(playerId: number, kind: FeedbackKind, message: string, at: Date): Promise<void>;
  countSince(playerId: number, since: Date): Promise<number>;
}
