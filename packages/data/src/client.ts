// The client row model adapter: load every row of a DataSource, then give the rows to the
// engine (`constructTable({ data })`). The engine sorts, filters and groups on the client.
import { LIMITS, type RowsRequest } from '@ember-lattice/protocol'
import type { DataSource } from './types.ts'

export interface LoadAllOptions {
  /** Rows in one request. Default and maximum: the protocol page limit. */
  pageSize?: number
  signal?: AbortSignal
}

/** Ask for pages until a page is short. The rows come in the order of the key column. */
export async function loadAllRows<Row>(
  source: DataSource<Row>,
  { pageSize = LIMITS.maxPage, signal = new AbortController().signal }: LoadAllOptions = {},
): Promise<Row[]> {
  const size = Math.min(Math.max(Math.floor(pageSize), 1), LIMITS.maxPage)
  const rows: Row[] = []
  for (;;) {
    const request: RowsRequest = {
      v: 1,
      range: { start: rows.length, end: rows.length + size },
      sort: [],
      filter: null,
      group: { by: [], keys: [] },
      aggregate: [],
    }
    const page = await source.getRows(request, signal)
    rows.push(...page.rows)
    if (page.rows.length < size || (page.count !== undefined && rows.length >= page.count)) {
      return rows
    }
  }
}
