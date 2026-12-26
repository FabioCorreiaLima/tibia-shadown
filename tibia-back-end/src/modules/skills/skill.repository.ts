import type { Skill } from "./skill-rules.js";

/** Training points not used yet (home_player.training_points); the skills themselves are read with the character. */
export interface SkillRepository {
  points(playerId: number): Promise<number>;
  /** Adds points and says how many there are now. */
  add(playerId: number, amount: number): Promise<number>;
  /** Writes the new value of a skill and takes its price; false, changing nothing, without enough points. */
  train(playerId: number, skill: Skill, value: number, cost: number): Promise<boolean>;
}
