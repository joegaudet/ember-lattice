// A block cache for one level of rows: blocks of `blockSize` rows, LRU eviction above
// `maxBlocks`, and abort of the blocks that leave the view while they load.
import { LIMITS, type RowsRequest, type RowsResponse } from '@ember-lattice/protocol'
import { Block, BlockState } from './block.ts'
import { LruMap } from './lru.ts'

export interface BlockCacheOptions<Row> {
  blockSize: number
  maxBlocks: number
  /** Make the request of a block. */
  request(block: Block<Row>): RowsRequest
  fetch(request: RowsRequest, signal: AbortSignal): Promise<RowsResponse<Row>>
  /** Called after each block loads. */
  onLoad?(block: Block<Row>, response: RowsResponse<Row>): void
  /** Called when a load starts or ends, for the pending count. */
  onPending?(delta: number): void
}

export function checkBlockOptions(blockSize: number, maxBlocks: number) {
  if (!Number.isInteger(blockSize) || blockSize < 1 || blockSize > LIMITS.maxPage) {
    throw new Error(`blockSize must be an integer from 1 to ${LIMITS.maxPage}`)
  }
  if (!Number.isInteger(maxBlocks) || maxBlocks < 1) {
    throw new Error('maxBlocks must be a positive integer')
  }
}

export class BlockCache<Row> {
  readonly blocks: LruMap<number, Block<Row>>

  private options: BlockCacheOptions<Row>
  /** The blocks that `hold` asked for: a view change does not abort them while they load. */
  private held = new Set<number>()
  /** The promise of each load in flight. It resolves when the block is loaded or failed. */
  private loads = new Map<Block<Row>, Promise<void>>()

  constructor(options: BlockCacheOptions<Row>) {
    this.options = options
    this.blocks = new LruMap(options.maxBlocks, (_, block) => block.abort())
  }

  get blockSize() {
    return this.options.blockSize
  }

  /** The block of a row, if the cache has it. It does not change the use order (render path). */
  blockOf(index: number): Block<Row> | undefined {
    return this.blocks.get(Math.floor(index / this.options.blockSize))
  }

  rowAt(index: number): Row | undefined {
    const block = this.blockOf(index)
    return block?.rows[index - block.start]
  }

  /**
   * Make the rows `start` to `end` (exclusive) loaded: load the missing blocks, abort the
   * blocks in flight outside the range, and evict the oldest blocks above `maxBlocks`.
   */
  ensure(start: number, end: number) {
    const size = this.options.blockSize
    const wanted = new Set<number>()
    for (let b = Math.floor(start / size); b * size < Math.max(end, start + 1); b++) wanted.add(b)
    for (const block of [...this.blocks.values()]) {
      if (block.busy && !wanted.has(block.index) && !this.held.has(block.index)) {
        this.blocks.delete(block.index)
      }
    }
    for (const b of wanted) {
      let block = this.blocks.get(b)
      if (!block) {
        block = new Block<Row>(b, b * size)
        this.blocks.set(b, block)
      } else this.blocks.touch(b)
      if (block.state === BlockState.Idle || block.state === BlockState.Stale) this.load(block)
    }
    this.blocks.evict(new Set([...wanted, ...this.held]))
  }

  /**
   * Load the rows `start` to `end` (exclusive), also outside the view (ADR 0028). The blocks
   * stay in the cache while they load, and a view change does not abort them. The promise
   * resolves when each block is loaded or failed. A range of more than `maxBlocks` blocks can
   * evict its first blocks when the last blocks load.
   */
  hold(start: number, end: number): Promise<void> {
    const size = this.options.blockSize
    const indexes: number[] = []
    for (let b = Math.floor(start / size); b * size < Math.max(end, start + 1); b++) indexes.push(b)
    const waits: Promise<void>[] = []
    for (const b of indexes) {
      let block = this.blocks.get(b)
      if (!block) {
        block = new Block<Row>(b, b * size)
        this.blocks.set(b, block)
      } else this.blocks.touch(b)
      this.held.add(b)
      if (block.state === BlockState.Idle || block.state === BlockState.Stale) this.load(block)
      else if (block.state === BlockState.Failed) continue
      const wait = this.loads.get(block)
      if (wait) waits.push(wait)
    }
    this.blocks.evict(this.held)
    return Promise.all(waits).then(() => {
      for (const b of indexes) this.held.delete(b)
    })
  }

  load(block: Block<Row>) {
    const signal = block.begin()
    if (!signal) return
    const request = this.options.request(block)
    this.options.onPending?.(1)
    const done = this.options
      .fetch(request, signal)
      .then(
        response => {
          if (signal.aborted) return
          block.finish(response)
          this.options.onLoad?.(block, response)
        },
        (error: unknown) => {
          if (!signal.aborted) block.failWith(error)
        },
      )
      .finally(() => {
        this.loads.delete(block)
        this.options.onPending?.(-1)
      })
    this.loads.set(block, done)
  }

  /** Mark every loaded block stale. With `purge`, drop them all. */
  refresh(purge: boolean) {
    if (purge) {
      this.held.clear()
      this.blocks.clear()
      return
    }
    for (const block of this.blocks.values()) block.invalidate()
  }

  /** Load the failed blocks again. */
  retryFailed() {
    for (const block of this.blocks.values()) {
      if (block.state === BlockState.Failed) this.load(block)
    }
  }

  /** Update the rows with these ids in place. Returns the ids it found. */
  update(rows: readonly Row[], getRowId: (row: Row) => string): Set<string> {
    const byId = new Map(rows.map(row => [getRowId(row), row]))
    const found = new Set<string>()
    for (const block of this.blocks.values()) {
      let changed = false
      const next = block.rows.map(row => {
        const id = getRowId(row)
        const update = byId.get(id)
        if (!update) return row
        found.add(id)
        changed = true
        return update
      })
      if (changed) block.replaceRows(next)
    }
    return found
  }
}
