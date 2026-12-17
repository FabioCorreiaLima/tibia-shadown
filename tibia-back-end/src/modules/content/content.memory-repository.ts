import type { ContentItem, ContentMerchant, ContentRepository } from "./content.repository.js";

/** Content kept in memory, for the tests. */
export class InMemoryContentRepository implements ContentRepository {
  constructor(
    private readonly data: {
      version: number;
      items: Array<[string, ContentItem]>;
      merchants: Array<[string, ContentMerchant]>;
    } = { version: 0, items: [], merchants: [] },
  ) {}

  async version() {
    return this.data.version;
  }

  async items() {
    return this.data.items;
  }

  async merchants() {
    return this.data.merchants;
  }
}
