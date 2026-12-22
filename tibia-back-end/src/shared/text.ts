/** A name as it is kept: one space between words and one way to write each accent, so two names that look the same are the same. */
export const tidyName = (name: string) => name.normalize("NFC").trim().replace(/\s+/g, " ");

/** The pattern for `ilike` that finds this text anywhere, with its % and _ read as plain characters. */
export const containing = (text: string) => `%${text.replace(/[%_\\]/g, "\\$&")}%`;
