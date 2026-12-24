/** What a daily task counts: monsters defeated, stages cleared or runs finished. */
export type DailyTaskKind = "kills" | "clears" | "runs";

/** One task that can be drawn for a day (home_daily_task). */
export interface DailyTaskDefinition {
  key: string;
  title: string;
  description: string;
  kind: DailyTaskKind;
  target: number;
  minLevel: number;
  rewardGems: number;
}

/** A character's task for one day (home_daily_task_progress). */
export interface DailyTaskProgress {
  key: string;
  progress: number;
  claimed: boolean;
}

export interface DailyTaskRepository {
  /** The active tasks, in a stable order. */
  definitions(): Promise<DailyTaskDefinition[]>;
  /** The tasks already drawn for this character and day; empty when none yet. */
  day(playerId: number, day: string): Promise<DailyTaskProgress[]>;
  /** Saves the day's draw; a second draw for the same day keeps the first. */
  draw(playerId: number, day: string, keys: string[]): Promise<void>;
  /** Adds what each kind counted to every unclaimed task of it drawn for the day, up to its target. */
  addProgress(playerId: number, day: string, counted: Record<DailyTaskKind, number>): Promise<void>;
  /** Marks the task claimed; false when it was not drawn, not finished or already claimed. */
  claim(playerId: number, day: string, key: string): Promise<boolean>;
}
