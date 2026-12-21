/** What a character has that no other module keeps: talents and learned spells. */
export interface GameStateRepository {
  /** The talents the character took, in the order they were taken (home_player_talent). */
  talents(playerId: number): Promise<string[]>;
  /** Replaces the character's talents. */
  saveTalents(playerId: number, talents: string[]): Promise<void>;
  /** Names of the spells the character learned besides the ones its vocation starts with (home_spellsplayer). */
  learnedSpells(playerId: number): Promise<string[]>;
}
