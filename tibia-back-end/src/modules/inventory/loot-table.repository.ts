/** One item of a monster's list; the weight is how often it comes out compared with the others. */
export interface LootTableItem {
  id: string;
  weight: number;
  min: number;
  max: number;
  /** A rare prize: it falls whatever the level of the stage. */
  anyLevel?: boolean;
}

/** A monster of a stage and what it can drop at any level. */
export interface StageCreature {
  /** The game's key of the monster (home_monster.game_key). */
  key: string;
  name: string;
  /** The kind of monster ("skeleton"), as in the creature of the day. */
  family: string;
  boss: boolean;
  /** How common it is in the stage; 0 for one that only passes by and drops nothing. */
  quantity: number;
  items: LootTableItem[];
}

/** Where the lists are read from: all the stages at once, by the stage's key. */
export interface LootTableSource {
  all(): Promise<Map<string, StageCreature[]>>;
}

export interface LootTableRepository {
  forStage(stageId: string): Promise<StageCreature[]>;
}
