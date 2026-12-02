/**
 * Hard limits on a request. They stop hostile input before it costs memory, stack or SQL.
 * The JSON Schema reads the same values. Servers must also cap the request body size.
 */
export const LIMITS = {
  /** Nesting of `and`, `or` and `not`. A leaf at the root has depth 1. */
  maxFilterDepth: 16,
  /** All nodes in one filter tree. */
  maxFilterNodes: 256,
  /** All `in`, `notIn` and range values in one filter tree. Each one is a SQL bind parameter. */
  maxFilterValues: 1000,
  /** Items in one list: `in` values, `and`/`or` nodes, `columns`, aggregates. */
  maxList: 1000,
  maxSort: 16,
  /** `group.by` and `pivot.by`. */
  maxGroupBy: 16,
  /** Rows in one page: `end - start`, or `limit`. */
  maxPage: 10_000,
  maxString: 1024,
  maxSearch: 256,
  maxCursor: 4096,
  /** `parseRowsRequest` stops after this many errors. */
  maxErrors: 50,
} as const
