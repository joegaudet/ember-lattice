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
  /** Keys in `tree.keys`: the depth of the parent row. */
  maxTreeDepth: 16,
  /** Rows in one page: `end - start`, or `limit`. */
  maxPage: 10_000,
  maxString: 1024,
  maxSearch: 256,
  maxCursor: 4096,
  /**
   * Distinct `pivot.by` value tuples in the scope of a request. The values come from the data, so
   * `evaluate` checks this at run time. A server counts them before it builds the pivot SQL.
   */
  maxPivotValues: 200,
  /** `parseRowsRequest` stops after this many errors. */
  maxErrors: 50,
} as const
