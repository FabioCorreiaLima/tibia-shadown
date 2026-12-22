/** What the game needs to know about a character (a home_player row). */
export interface Player {
  id: number;
  accountId: number;
  name: string;
  level: number;
  experience: number;
  vocationId: number | null;
  vocationName: string | null;
  health: number;
  healthMax: number;
  mana: number;
  manaMax: number;
  magicLevel: number;
  skillAttack: number;
  skillDefense: number;
  balance: number;
  sex: number;
  townId: number | null;
  serverId: number | null;
  currentLocationId: number | null;
  isOnline: boolean;
  outfitName: string;
  /** True for the characters of a GM's account (see gm.ts). */
  isGm?: boolean;
}

export interface NewPlayer {
  accountId: number;
  name: string;
  vocationId: number;
  sex: number;
  townId: number | null;
  serverId: number | null;
}

/** Fields the game may send back after a session. Everything is optional. */
export interface PlayerProgress {
  level?: number;
  experience?: number;
  health?: number;
  healthMax?: number;
  mana?: number;
  manaMax?: number;
  magicLevel?: number;
  skillAttack?: number;
  skillDefense?: number;
  balance?: number;
  currentLocationId?: number | null;
}
