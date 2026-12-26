/**
 * What a mission asks for:
 *   kills   beat `amount` monsters of the kind `target`, in any stage
 *   clear   win the stage `target` `amount` times
 *   danger  win the stage `target` at the danger level `amount` or above
 */
export type QuestKind = "kills" | "clear" | "danger";

/** A chapter of the story (home_quest with a game_key). */
export interface Quest {
  key: string;
  title: string;
  description: string;
  requiredLevel: number;
  kind: QuestKind;
  /** The key of the monster or of the stage. */
  target: string;
  /** Its name, for the game to show. */
  targetName: string;
  amount: number;
  gold: number;
  experience: number;
  training: number;
  items: { id: string; qty: number }[];
}

export interface QuestRepository {
  /** Every chapter, in the order of the story. */
  list(): Promise<Quest[]>;
  /** The chapters whose prize was already paid, from the gold's history. */
  claimed(playerId: number): Promise<string[]>;
}
