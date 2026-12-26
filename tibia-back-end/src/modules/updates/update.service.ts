import { TtlCache } from "../../shared/ttl-cache.js";
import type { UpdateRepository } from "./update.repository.js";

const NOTES_TTL_MS = 60_000;
const MOST_NOTES = 10;

/** What is new in the game, version by version. */
export class UpdateService {
  private readonly cache: TtlCache<Awaited<ReturnType<UpdateRepository["latest"]>>>;

  constructor(private readonly updates: UpdateRepository, now?: () => number) {
    this.cache = new TtlCache(NOTES_TTL_MS, now);
  }

  async latest() {
    const notes = await this.cache.get("all", () => this.updates.latest(MOST_NOTES));
    return {
      items: notes.map(({ date, text }) => {
        const [title = "", ...lines] = text.split("\n").map((line) => line.trim()).filter(Boolean);
        return { date: date.toISOString(), title, lines };
      }),
    };
  }
}
