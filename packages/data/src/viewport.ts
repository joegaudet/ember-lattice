// The viewport row model (plan 5.2): the grid reports the rows in view, the source sends only
// those rows, and it pushes their changes. For live data at a high rate.
import { tracked } from '@glimmer/tracking'
import type { TableFeatures } from '@ember-lattice/core'
import type { Transaction } from '@ember-lattice/protocol'
import { BaseRowModel, type RowModelOptions } from './base.ts'
import { toRowsRequest } from './request.ts'

/** One row in view. Each row has its own tag, so a live update renders only its row. */
class RowSlot<Row> {
  @tracked row: Row
  constructor(row: Row) {
    this.row = row
  }
}

export interface ViewportRowModelOptions<
  TFeatures extends TableFeatures,
  Row extends object,
> extends RowModelOptions<TFeatures, Row> {
  /** Rows to ask for on each side of the view. Default 10. */
  overscan?: number
}

export class ViewportRowModel<
  TFeatures extends TableFeatures,
  Row extends object,
> extends BaseRowModel<TFeatures, Row> {
  @tracked private count: number | null = null
  /** The rows of the last response, by display index. */
  @tracked private slots = new Map<number, RowSlot<Row>>()
  private ids = new Map<string, number>()
  private controller: AbortController | null = null
  private loaded = ''
  private key: string | null = null
  private overscan: number
  private stop: () => void

  /**
   * A function that makes the model from a table, for `@rowModel` of a grid in the template form:
   * the grid makes the table from its declarations, then calls the function (ADR 0028). The grid
   * gives that table the `manual*` options. Give it the features of the query in `@features`.
   * The model has the row type of `source`, so the grid has it too.
   */
  static forGrid<TFeatures extends TableFeatures, Row extends object>(
    options: Omit<ViewportRowModelOptions<TFeatures, Row>, 'table'>,
  ): (table: object) => ViewportRowModel<TFeatures, Row> {
    return table => new this({ ...options, table } as ViewportRowModelOptions<TFeatures, Row>)
  }

  constructor(options: ViewportRowModelOptions<TFeatures, Row>) {
    super(options)
    this.overscan = options.overscan ?? 10
    // Live changes are batched: all the changes of one frame render once.
    this.stop = this.source.subscribe?.(tx => void this.applyTransactionAsync(tx)) ?? (() => {})
  }

  /** Stop the live updates and abort the request in flight. */
  disconnect() {
    this.stop()
    this.controller?.abort()
  }

  get rowCount(): number | null {
    return this.count
  }

  get displayCount(): number {
    return this.count ?? Math.max(this.range[1], 1)
  }

  rowAt(index: number) {
    const row = this.slots.get(index)?.row
    return row === undefined ? undefined : this.engineRow(row, index)
  }

  protected flush() {
    const key = this.queryKey
    if (key !== this.key) {
      this.key = key
      this.loaded = ''
      this.count = null
    }
    const start = Math.max(this.range[0] - this.overscan, 0)
    const end = this.range[1] + this.overscan
    const want = `${key}:${start}:${end}`
    if (want === this.loaded) return
    this.loaded = want
    this.controller?.abort()
    const controller = new AbortController()
    this.controller = controller
    const request = toRowsRequest(this.query, { range: { start, end }, count: true })
    this.onPending(1)
    this.source
      .getRows(request, controller.signal)
      .then(
        response => {
          if (controller.signal.aborted) return
          const slots = new Map<number, RowSlot<Row>>()
          this.ids.clear()
          response.rows.forEach((row, i) => {
            slots.set(start + i, new RowSlot(row))
            this.ids.set(this.rowId(row), start + i)
          })
          this.slots = slots
          if (response.count !== undefined) this.count = response.count
        },
        () => {
          // A failed or aborted range keeps the old rows. The next range asks again.
          if (!controller.signal.aborted) this.loaded = ''
        },
      )
      .finally(() => this.onPending(-1))
  }

  /** Updates change the rows in view in place. Adds and removes ask for the range again. */
  applyTransaction(tx: Transaction<Row>) {
    for (const row of tx.update ?? []) {
      const index = this.ids.get(this.rowId(row))
      const slot = index === undefined ? undefined : this.slots.get(index)
      if (slot) slot.row = row
    }
    if (tx.add?.length || tx.remove?.length) {
      this.loaded = ''
      this.schedule()
    }
  }

  refresh() {
    this.loaded = ''
    this.schedule()
  }
}
