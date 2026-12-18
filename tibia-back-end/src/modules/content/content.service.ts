import { POINTS_PER_LEVELS } from "../game-state/talent-tree.js";
import type { ContentRepository, ContentVocation, GameContent } from "./content.repository.js";

/**
 * Builds the content the game downloads. The answer is kept in memory per
 * version, so many players opening the game do not each read every table.
 */
export class ContentService {
  private cached: GameContent | null = null;

  constructor(private readonly content: ContentRepository) {}

  version(): Promise<number> {
    return this.content.version();
  }

  async get(): Promise<GameContent> {
    const version = await this.content.version();
    if (this.cached && this.cached.version === version) return this.cached;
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
    for (const [key, spell] of spells) withSpells[spell.vocation]?.spells.push(key);
    this.cached = {
      version,
      items: Object.fromEntries(items),
      merchants: Object.fromEntries(merchants),
      vocations: withSpells,
      spells: Object.fromEntries(spells),
      // Before migration 009 there is no tree row: the server's own numbers stand in.
      talents: { ...(tree ?? { columns: 5, rows: 5, points_per_levels: POINTS_PER_LEVELS }), nodes: talents },
    };
    return this.cached;
  }
}
