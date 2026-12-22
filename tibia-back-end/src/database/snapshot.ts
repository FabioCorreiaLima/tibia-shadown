/**
 * Copies in-memory collections and returns a function that puts them back,
 * in place, as they were. For the repositories the tests use.
 */
export function snapshotOf(...collections: (Map<unknown, unknown> | Set<unknown> | unknown[])[]): () => void {
  const copies = collections.map((c) => structuredClone(c));
  return () => {
    collections.forEach((c, i) => {
      const copy = copies[i]!;
      if (Array.isArray(c)) c.splice(0, c.length, ...(copy as unknown[]));
      else if (c instanceof Map) {
        c.clear();
        for (const [k, v] of copy as Map<unknown, unknown>) c.set(k, v);
      } else {
        c.clear();
        for (const v of copy as Set<unknown>) c.add(v);
      }
    });
  };
}
