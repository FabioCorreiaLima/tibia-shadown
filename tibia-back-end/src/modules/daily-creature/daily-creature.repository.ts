/** A kind of monster that can be the creature of the day (home_daily_creature). */
export interface DailyCreature {
  /** The monster family in the game's roster, e.g. "skeleton". */
  family: string;
  name: string;
  description: string;
  experienceMultiplier: number;
}

export interface DailyCreatureRepository {
  /** The active creatures, in a stable order. */
  list(): Promise<DailyCreature[]>;
}
