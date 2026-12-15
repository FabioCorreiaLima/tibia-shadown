export interface Spell {
  id: number;
  name: string;
  words: string | null;
  image: string | null;
  group: string | null;
  vocation: string | null;
  level: number;
  mana: number;
  price: number;
  premium: boolean;
  healMin: number;
  healMax: number;
}

export interface PlayerSpell extends Spell {
  learned: boolean;
}

export interface SpellRepository {
  list(vocation?: string): Promise<Spell[]>;
  listForPlayer(playerId: number): Promise<PlayerSpell[]>;
}
