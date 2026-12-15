import { NotFoundError } from "../../shared/errors.js";
import type { ItemFilter, ItemRepository } from "./item.repository.js";

export class ItemService {
  constructor(private readonly items: ItemRepository) {}

  list(filter: ItemFilter) {
    return this.items.list(filter);
  }

  types() {
    return this.items.listTypes();
  }

  async get(id: number) {
    const item = await this.items.findById(id);
    if (!item) throw new NotFoundError("Item");
    return item;
  }
}
