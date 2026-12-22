interface Entry<T> { value: Promise<T>; until: number }

/**
 * Keeps answers for a while. Requests that arrive while one is being read wait
 * for that same read, so many players at once cost the database one query.
 * A failure is not kept.
 */
export class TtlCache<T> {
  private readonly entries = new Map<string, Entry<T>>();

  constructor(private readonly ttlMs: number, private readonly now: () => number = Date.now, private readonly maxEntries = 100) {}

  get(key: string, load: () => Promise<T>): Promise<T> {
    const known = this.entries.get(key);
    // Whoever started the read gets its error; the others try by themselves.
    if (known && known.until > this.now()) return known.value.catch(load);
    this.entries.delete(key);
    // Oldest first out, so the memory used never grows past the cap.
    if (this.entries.size >= this.maxEntries) this.entries.delete(this.entries.keys().next().value!);
    const entry: Entry<T> = { value: load(), until: this.now() + this.ttlMs };
    this.entries.set(key, entry);
    entry.value.catch(() => {
      if (this.entries.get(key) === entry) this.entries.delete(key);
    });
    return entry.value;
  }

  /** Reads everything again from now on, after a change made here. */
  clear() {
    this.entries.clear();
  }
}
