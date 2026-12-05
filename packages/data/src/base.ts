// The parts that every row model shares: the table binding, engine rows for loaded data, the
// query key, the pending count and the visible range from the grid.
import { tracked } from '@glimmer/tracking'
import { constructRow } from '@ember-lattice/core'
import type { Row as EngineRow, Table, TableFeatures, Table_Internal } from '@ember-lattice/core'
import type { Transaction } from '@ember-lattice/protocol'
import { TransactionBatcher } from './batch.ts'
import type { QueryState } from './request.ts'
import type { DataSource } from './types.ts'

export interface RowModelOptions<TFeatures extends TableFeatures, Row extends object> {
  source: DataSource<Row>
  /** The table. Give it `manualSorting`, `manualFiltering`, `manualGrouping` and `manualPagination`. */
  table: Table<TFeatures, Row>
}

export abstract class BaseRowModel<TFeatures extends TableFeatures, Row extends object> {
  /** The number of requests in flight. */
  @tracked pending = 0
  readonly source: DataSource<Row>
  protected table: Table_Internal<TFeatures, Row>
  protected range: [number, number] = [0, 0]
  private rows = new WeakMap<Row, EngineRow<TFeatures, Row>>()
  private scheduled = false
  private batcher = new TransactionBatcher<Transaction<Row>>(list => {
    for (const tx of list) this.applyTransaction(tx)
  })

  /**
   * A function that makes the model from a table, for `@rowModel` of a grid in the template form:
   * the grid makes the table from its declarations, then calls the function (ADR 0028). The grid
   * gives that table the `manual*` options. Give it the features of the query in `@features`.
   */
  static forGrid<Options extends { table: unknown }, Model>(
    this: new (options: Options) => Model,
    options: Omit<Options, 'table'>,
  ): (table: object) => Model {
    return table => new this({ ...options, table } as Options)
  }

  constructor(options: RowModelOptions<TFeatures, Row>) {
    this.source = options.source
    // The same cast as the core row models: the public table is the internal table.
    this.table = options.table as unknown as Table_Internal<TFeatures, Row>
  }

  /** True when no request is in flight. */
  get idle() {
    return this.pending === 0
  }

  /** The engine state that changes the rows of the server. */
  get query(): QueryState {
    const state = this.table.store.state
    return {
      sorting: state.sorting,
      columnFilters: state.columnFilters,
      globalFilter: state.globalFilter,
      grouping: state.grouping,
    }
  }

  /** A string that changes when the query changes. The grid passes it to its range modifier. */
  get queryKey(): string {
    return JSON.stringify(this.query)
  }

  protected onPending = (delta: number) => {
    this.pending += delta
  }

  /** The engine row of a data row: the table's columns read its values. */
  protected engineRow(original: Row, index: number, depth = 0): EngineRow<TFeatures, Row> {
    let row = this.rows.get(original)
    if (!row) {
      row = constructRow(this.table, this.rowId(original), original, index, depth)
      this.rows.set(original, row)
    }
    return row
  }

  protected rowId(original: Row): string {
    return this.source.getRowId(original)
  }

  /**
   * The grid calls this after each render with the rows in view (`end` is exclusive). The
   * work runs in a microtask: never during render, and once for many calls.
   */
  setRange(start: number, end: number) {
    this.range = [start, end]
    this.schedule()
  }

  protected schedule() {
    if (this.scheduled) return
    this.scheduled = true
    queueMicrotask(() => {
      this.scheduled = false
      this.flush()
    })
  }

  protected abstract flush(): void

  abstract applyTransaction(tx: Transaction<Row>): void

  /** Apply the transaction with the other transactions of this frame, in one update. */
  applyTransactionAsync(tx: Transaction<Row>): Promise<void> {
    return this.batcher.add(tx)
  }
}
