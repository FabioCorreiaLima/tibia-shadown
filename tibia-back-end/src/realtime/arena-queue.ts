import type { Session } from "./session.js";

interface QueueDeps {
  /** Can start a fight now: in town, not leaving, not already in one. */
  free: (s: Session) => boolean;
  bracketOf: (level: number) => string;
}

/** The characters looking for an opponent in the arena, in the order they came. */
export class ArenaQueue {
  private waiting: Session[] = [];
  /** Pairs that can't fight again today, skipped until one of the two leaves the queue. */
  private readonly refused = new Set<string>();

  constructor(private readonly deps: QueueDeps) {}

  get size() {
    return this.waiting.length;
  }

  has(s: Session) {
    return this.waiting.includes(s);
  }

  add(s: Session) {
    this.waiting.push(s);
  }

  /** False when the character was not in the queue. */
  remove(s: Session): boolean {
    if (!this.has(s)) return false;
    this.waiting = this.waiting.filter((o) => o !== s);
    for (const pair of this.refused) if (pair.split("-").includes(String(s.id))) this.refused.delete(pair);
    return true;
  }

  refuse(a: Session, b: Session) {
    this.refused.add(pairKey(a, b));
  }

  /** Who fights whom now: the first two of each level range who may. */
  pairs(): [Session, Session][] {
    const found: [Session, Session][] = [];
    const taken = new Set<Session>();
    for (const [i, a] of this.waiting.entries()) {
      if (taken.has(a) || !this.deps.free(a)) continue;
      const b = this.waiting.slice(i + 1).find((o) => !taken.has(o) && this.canFight(a, o));
      if (!b) continue;
      taken.add(a).add(b);
      found.push([a, b]);
    }
    return found;
  }

  private canFight(a: Session, b: Session) {
    return this.deps.free(b) && this.deps.bracketOf(a.level) === this.deps.bracketOf(b.level) && !this.refused.has(pairKey(a, b));
  }
}

function pairKey(a: Session, b: Session) {
  return [a.id, b.id].sort((x, y) => x - y).join("-");
}
