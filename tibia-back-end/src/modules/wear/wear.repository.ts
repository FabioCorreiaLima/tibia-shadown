/** The worn-down items of each character (home_equipmentwear). An item without a row is as good as new. */
export interface WearRepository {
  list(playerId: number): Promise<Array<{ itemKey: string; usesLeft: number }>>;
  save(playerId: number, items: { itemKey: string; usesLeft: number }[]): Promise<void>;
  /** Back to new. */
  clear(playerId: number, itemKeys: string[]): Promise<void>;
}
