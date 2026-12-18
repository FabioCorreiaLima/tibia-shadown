/** Where idle training is kept: one open session per character at most. */
export interface IdleTrainingRepository {
  /** When this character started training, or null when it isn't training. */
  find(playerId: number): Promise<Date | null>;
  /** Starts training; false when the character was already training. */
  start(playerId: number, startedAt: Date): Promise<boolean>;
  /** Ends training and says when it had started; null when it wasn't training. */
  finish(playerId: number): Promise<Date | null>;
}
