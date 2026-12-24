import { z } from "zod";
import { addressId } from "./fields.js";

export const paginationQuery = z.object({
  page: z.coerce.number().int().min(1).max(100_000).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(30),
});

export type Pagination = z.infer<typeof paginationQuery>;

export interface Page<T> {
  items: T[];
  page: number;
  pageSize: number;
  total: number;
}

export function offsetOf(p: Pagination): number {
  return (p.page - 1) * p.pageSize;
}

export const idParam = z.object({ id: addressId });
