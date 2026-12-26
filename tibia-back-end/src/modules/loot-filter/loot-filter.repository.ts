/** The items each character doesn't want to carry (home_ignoredloot). */
export interface LootFilterRepository {
  list(playerId: number): Promise<string[]>;
  set(playerId: number, itemKey: string, ignored: boolean): Promise<void>;
}
