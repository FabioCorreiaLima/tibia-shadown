import { z } from "zod";

/** Fields that several routes take, with the same limits everywhere. */

/** An item's key in the game (home_item.game_key). */
export const itemKey = z.string().min(1).max(64).regex(/^[a-z0-9_]+$/);

/** A place in the bag. */
export const bagIndex = z.number().int().min(0).max(999);
