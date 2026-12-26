import { z } from "zod";
import { cleanLines } from "../text.js";

/**
 * The fields the game sends, each with one rule for every route and for the
 * online world. A body is a z.strictObject: a field the server doesn't know is
 * refused, since ignoring a misspelled "quantity" would sell a different amount.
 */

/** A key of the game's tables: an item, a stage, a chest, an outfit... */
export const gameKey = z.string().min(1).max(64).regex(/^[a-z0-9_]+$/);

/** The id of a row, in a body. */
export const rowId = z.number().int().positive();

/** The id of a row, in an address: only its digits, not "0x10", "1e3" or " 1". */
export const addressId = z.string().regex(/^[1-9]\d{0,15}$/).transform(Number).pipe(rowId);

/** A place in the bag. */
export const bagIndex = z.number().int().min(0).max(999);

/** How many of an item; `max` is the rule of who asks. */
export const quantityUpTo = (max: number) => z.number().int().min(1).max(max);

/** The most of an item destroyed at once; the bag says how many there are. */
export const MOST_AT_ONCE = 10_000;

/** The danger a stage is played at; the service says which ones the character opened. */
export const dangerLevel = z.number().int().min(0).max(20).default(0);

/** Monsters the game says it beat; the server counts only what fits in the time played. */
export const killCount = z.number().int().min(0).max(100_000);

/** The same kills by kind of monster; the bestiary counts only the ones of the stage, which has some six. */
export const killsByMonster = z.record(gameKey, killCount)
  .refine((kills) => Object.keys(kills).length <= 40, "Too many kinds of monsters");

/** The luck with items the game says the character had; the drops ask for LOOT_RULES.fortune.steps at most. */
export const fortuneSteps = z.number().int().min(0).max(100);

/** What a player looks for in a list. */
export const searchText = z.string().trim().max(60).optional();

/** A text of several lines, without the characters nobody sees. */
export const writtenText = (min: number, max: number) => z.string().overwrite(cleanLines).min(min).max(max);
