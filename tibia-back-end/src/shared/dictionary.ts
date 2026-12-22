/**
 * An object to look things up in by a name that came from outside. It has only
 * the entries given: a plain object would also answer to "constructor".
 */
export const dictionary = <T>(entries: Iterable<readonly [string, T]>): Record<string, T> =>
  Object.assign(Object.create(null) as Record<string, T>, Object.fromEntries(entries));
