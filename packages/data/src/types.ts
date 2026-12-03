// The DataSource interface (plan 5.1). A row model asks a data source for rows; the source hides
// the server. All messages are the protocol types, so every adapter speaks the same shape.
import type {
  MutateResult,
  RowOp,
  RowsRequest,
  RowsResponse,
  Transaction,
} from '@ember-lattice/protocol'

/** What the server does. The row model does the rest on the client when it can. */
export interface DataSourceCapabilities {
  sort: boolean
  filter: boolean
  group: boolean
  aggregate: boolean
  pivot: boolean
  tree: boolean
  count: boolean
  transactions: boolean
  push: boolean
}

export interface DataSource<Row> {
  readonly capabilities: DataSourceCapabilities
  /** Every request takes a signal. A fast scroll aborts the requests of old blocks. */
  getRows(request: RowsRequest, signal: AbortSignal): Promise<RowsResponse<Row>>
  /** Live updates. Returns the function that stops them. */
  subscribe?(onChange: (tx: Transaction<Row>) => void): () => void
  /** Edits, and drag to group. */
  mutate?(ops: RowOp<Row>[]): Promise<MutateResult<Row>>
  getRowId(row: Row): string
}
