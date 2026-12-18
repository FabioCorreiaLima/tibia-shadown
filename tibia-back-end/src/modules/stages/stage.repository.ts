/** A hunting ground the town portal opens (game_stage). */
export interface Stage {
  id: string;
  title: string;
  description: string;
  levelRequired: number;
  sortOrder: number;
  available: boolean;
}

/** One character's record in one stage (game_stage_progress). */
export interface StageProgress {
  stageId: string;
  runs: number;
  clears: number;
  bestTimeSeconds: number | null;
  bestScore: number;
  totalKills: number;
  lastPlayedAt: Date;
}

export interface StageRunResult {
  cleared: boolean;
  timeSeconds: number;
  score: number;
  kills: number;
  experienceGained: number;
  goldGained: number;
}

export interface LeaderboardEntry {
  playerId: number;
  playerName: string;
  level: number;
  bestScore: number;
  bestTimeSeconds: number | null;
}

/** A run the server is timing (game_stage_open_run). */
export interface OpenStageRun {
  id: string;
  playerId: number;
  stageId: string;
  startedAt: Date;
  /** Danger level picked for this run, 0 for normal. */
  danger?: number;
}

/** The highest danger level a character has cleared in a stage (home_stage_danger). */
export interface StageDanger {
  stageId: string;
  bestCleared: number;
}

export interface StageRepository {
  /** Saves a new open run and drops the character's older ones and any older than `staleBefore`. */
  openRun(run: OpenStageRun, staleBefore: Date): Promise<void>;
  /** Removes an open run and returns it, so each run can be finished only once. */
  takeRun(id: string): Promise<OpenStageRun | null>;
  /** Reads an open run without ending it. */
  findRun(id: string): Promise<OpenStageRun | null>;
  list(): Promise<Stage[]>;
  findById(id: string): Promise<Stage | null>;
  listProgress(playerId: number): Promise<StageProgress[]>;
  recordRun(playerId: number, stageId: string, result: StageRunResult): Promise<StageProgress>;
  leaderboard(stageId: string, limit: number): Promise<LeaderboardEntry[]>;
  /** The danger levels this character has cleared, one row per stage. */
  listDanger(playerId: number): Promise<StageDanger[]>;
  /** Keeps the higher of the stored level and `level`. */
  recordDanger(playerId: number, stageId: string, level: number): Promise<void>;
}
