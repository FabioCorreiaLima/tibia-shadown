/** Time a character is spending offline, at the training camp or hunting in a stage. */
export interface OfflineSession {
  startedAt: Date;
  /** The stage it hunts in; null when it is training. */
  stageId: string | null;
}

/** Where offline time is kept: one open session per character at most, so nobody trains and hunts at once. */
export interface IdleTrainingRepository {
  /** What this character is doing offline, or null when it is around. */
  find(playerId: number): Promise<OfflineSession | null>;
  /** Opens a session; false when the character already has one. */
  start(playerId: number, session: OfflineSession): Promise<boolean>;
  /** Ends the session and returns it; null when there was none. */
  finish(playerId: number): Promise<OfflineSession | null>;
}
