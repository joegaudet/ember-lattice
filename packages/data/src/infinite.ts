// The infinite row model (plan 5.2): blocks of `blockSize` rows, an LRU block cache, and the
// sort and filter on the server.
import { tracked } from '@glimmer/tracking'
import type { TableFeatures } from '@ember-lattice/core'
import type { Aggregate, Transaction } from '@ember-lattice/protocol'
import { BaseRowModel, type RowModelOptions } from './base.ts'
import { BlockState, type Block } from './block.ts'
import { BlockCache, checkBlockOptions } from './block-cache.ts'
import { toRowsRequest } from './request.ts'

export interface InfiniteRowModelOptions<
  TFeatures extends TableFeatures,
  Row extends object,
> extends RowModelOptions<TFeatures, Row> {
  /** Rows in one block. Default 100. */
  blockSize?: number
  /** Blocks in the cache. Default 10. */
  maxBlocks?: number
  aggregate?: ReadonlyArray<Omit<Aggregate, 'as'>>
}

export class InfiniteRowModel<
  TFeatures extends TableFeatures,
  Row extends object,
> extends BaseRowModel<TFeatures, Row> {
  readonly blockSize: number
  readonly cache: BlockCache<Row>
  /** The total from the server, or null when it is not known. */
  @tracked private count: number | null = null
  /** The rows known to exist, when the count is not known. */
  @tracked private seen = 0
  private key: string | null = null

  constructor(options: InfiniteRowModelOptions<TFeatures, Row>) {
    super(options)
    this.blockSize = options.blockSize ?? 100
    const maxBlocks = options.maxBlocks ?? 10
    checkBlockOptions(this.blockSize, maxBlocks)
    const aggregate = options.aggregate
    this.cache = new BlockCache<Row>({
      blockSize: this.blockSize,
      maxBlocks,
      request: block =>
        toRowsRequest(this.query, {
          range: { start: block.start, end: block.start + this.blockSize },
          ...(aggregate && { aggregate }),
          count: block.index === 0 && this.source.capabilities.count,
        }),
      fetch: (request, signal) => this.source.getRows(request, signal),
      onLoad: (block, response) => this.onLoad(block, response.rows.length, response.count),
      onPending: this.onPending,
    })
  }

  get rowCount(): number | null {
    return this.count
  }

  /** The rows the grid shows: all rows, or the known rows and one block of skeleton rows. */
  get displayCount(): number {
    return this.count ?? this.seen + this.blockSize
  }

  rowAt(index: number) {
    const row = this.cache.rowAt(index)
    return row === undefined ? undefined : this.engineRow(row, index)
  }

  /** The state of the block of a row, or undefined when the cache has no block for it. */
  stateAt(index: number): BlockState | undefined {
    return this.cache.blockOf(index)?.state
  }

  failedAt(index: number): boolean {
    return this.cache.blockOf(index)?.state === BlockState.Failed
  }

  private onLoad(block: Block<Row>, length: number, count: number | undefined) {
    if (count !== undefined) this.count = count
    else if (length < this.blockSize) this.count = block.start + length
    else if (block.start + length > this.seen) this.seen = block.start + length
  }

  protected flush() {
    this.syncQuery()
    this.cache.ensure(...this.range)
  }

  /** A new sort or filter: the cached rows are of the old query. */
  private syncQuery() {
    const key = this.queryKey
    if (key !== this.key) {
      if (this.key !== null) this.reset()
      this.key = key
    }
  }

  /**
   * Load the rows `start` to `end` (exclusive), for example after a refused copy (ADR 0028).
   * Their blocks stay, also above `maxBlocks`, until the next call. The promise resolves when
   * each row is loaded or failed.
   */
  loadRange(start: number, end: number): Promise<void> {
    this.syncQuery()
    return this.cache.loadRange(start, end)
  }

  private reset() {
    this.cache.refresh(true)
    this.count = null
    this.seen = 0
  }

  /** Load the rows again. Without `purge` the old rows stay on screen until the new rows come. */
  refresh({ purge = false }: { purge?: boolean } = {}) {
    if (purge) this.reset()
    else this.cache.refresh(false)
    this.schedule()
  }

  retryFailed() {
    this.cache.retryFailed()
  }

  /**
   * Updates change the loaded rows in place. Adds and removes move rows between blocks, so
   * they make the blocks stale: the blocks load again and keep their rows until then.
   */
  applyTransaction(tx: Transaction<Row>) {
    if (tx.update?.length) this.cache.update(tx.update, row => this.rowId(row))
    if (tx.add?.length || tx.remove?.length) this.refresh()
  }
}
