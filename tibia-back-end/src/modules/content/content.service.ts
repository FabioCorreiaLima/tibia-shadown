import { POINTS_PER_LEVELS } from "../game-state/talent-tree.js";
import { dictionary } from "../../shared/dictionary.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import { EVERY_VOCATION, type ContentRepository, type ContentVocation, type GameContent } from "./content.repository.js";

/** A change made on the site shows in the game this long after, at most. */
const VERSION_TTL_MS = 10_000;

/**
 * Builds the content the game downloads. The answer is kept in memory per
 * version, so many players opening the game do not each read every table. The
 * version is asked again after VERSION_TTL_MS: one purchase needs it several times.
 */
export class ContentService {
  private readonly versions: TtlCache<number>;
  /** By version, and only the latest: a new version takes the place of the old one. */
  private readonly built = new TtlCache<GameContent>(Infinity, undefined, 1);

  constructor(private readonly content: ContentRepository, now: () => number = Date.now) {
    this.versions = new TtlCache(VERSION_TTL_MS, now);
  }

  version(): Promise<number> {
    return this.versions.get("version", () => this.content.version());
  }

  async get(): Promise<GameContent> {
    const version = await this.version();
    return this.built.get(String(version), () => this.build(version));
  }

  private async build(version: number): Promise<GameContent> {
    const [items, merchants, vocations, spells, tree, talents] = await Promise.all([
      this.content.items(),
      this.content.merchants(),
      this.content.vocations(),
      this.content.spells(),
      this.content.talentTree(),
      this.content.talents(),
    ]);
    // Each vocation lists its spells in the order the spells came.
    const withSpells: Record<string, ContentVocation> = {};
    for (const [key, vocation] of vocations) withSpells[key] = { ...vocation, spells: [] };
    for (const [key, spell] of spells) {
      const owners = spell.vocation === EVERY_VOCATION ? Object.values(withSpells) : [withSpells[spell.vocation]];
      for (const owner of owners) owner?.spells.push(key);
    }
    return {
      version,
      items: dictionary(items),
      merchants: dictionary(merchants),
      vocations: withSpells,
      spells: dictionary(spells),
      // Before migration 009 there is no tree row: the server's own numbers stand in.
      talents: { ...(tree ?? { columns: 5, rows: 5, points_per_levels: POINTS_PER_LEVELS }), nodes: talents },
    };
  }
}
