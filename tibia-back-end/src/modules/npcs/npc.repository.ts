/** A shop or quest NPC (home_npc) and what it trades. */
export interface Npc {
  id: number;
  name: string;
  type: string;
  locationId: number | null;
  active: boolean;
}

/** The site stores each NPC's buy and sell lists as JSON; the API passes them on as they are. */
export interface NpcTrade {
  npcId: number;
  buys: unknown;
  sells: unknown;
}

export interface NpcRepository {
  list(locationId?: number): Promise<Npc[]>;
  findById(id: number): Promise<Npc | null>;
  findTrade(npcId: number): Promise<NpcTrade>;
}
