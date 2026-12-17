import type { ContentRepository, GameContent } from "./content.repository.js";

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
    const [items, merchants] = await Promise.all([this.content.items(), this.content.merchants()]);
    this.cached = { version, items: Object.fromEntries(items), merchants: Object.fromEntries(merchants) };
    return this.cached;
  }
}
