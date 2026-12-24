/** Control characters (but the line break) and marks that hide text or turn its direction around. */
const HIDDEN = /[\u0000-\u0009\u000b-\u001f\u007f-\u009f\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/g;

/** The letters names are written with, for a regular expression: the ones the game's font has. */
export const NAME_LETTERS = "A-Za-zÀ-ÖØ-öø-ÿ";

/** A name as it is kept: one space between words and one way to write each accent, so two names that look the same are the same. */
export const tidyName = (name: string) => name.normalize("NFC").trim().replace(/\s+/g, " ");

/** A text of several lines without its hidden characters. */
export const cleanLines = (text: string) => text.replace(HIDDEN, " ").trim();

/** A text of one line, without hidden characters or repeated spaces, cut to `max`. */
export function cleanLine(text: string, max: number): string {
  // The cut may fall in the middle of an emoji: the half that is left goes too.
  return tidyName(cleanLines(text)).slice(0, max).replace(/[\ud800-\udbff]$/, "").trim();
}

/** The pattern for `ilike` that finds this text anywhere, with its % and _ read as plain characters. */
export const containing = (text: string) => `%${text.replace(/[%_\\]/g, "\\$&")}%`;
