import type {
  ContentItem,
  ContentMerchant,
  ContentRepository,
  ContentSpell,
  ContentTalentNode,
  ContentTalentTree,
  ContentVocation,
} from "./content.repository.js";

/** Content kept in memory, for the tests. */
export class InMemoryContentRepository implements ContentRepository {
  constructor(
    private readonly data: {
      version: number;
      items: Array<[string, ContentItem]>;
      merchants: Array<[string, ContentMerchant]>;
      vocations?: Array<[string, Omit<ContentVocation, "spells">]>;
      spells?: Array<[string, ContentSpell]>;
      talentTree?: ContentTalentTree;
      talents?: ContentTalentNode[];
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

  async vocations() {
    return this.data.vocations ?? [];
  }

  async spells() {
    return this.data.spells ?? [];
  }

  async talentTree() {
    return this.data.talentTree ?? null;
  }

  async talents() {
    return this.data.talents ?? [];
  }
}
