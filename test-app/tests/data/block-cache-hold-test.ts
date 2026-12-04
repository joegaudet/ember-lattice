// BlockCache.hold (ADR 0028): the grid asks a row model to load a range outside the view after a
// refused copy. A view change does not abort the held blocks.
import { module, test } from 'qunit'
import type { RowsResponse } from '@ember-lattice/protocol'
import { BlockCache, BlockState } from '@ember-lattice/data'

/** A cache of blocks of 10 rows whose loads wait until the test answers them. */
function setup(maxBlocks = 10) {
  const pending: Array<{ start: number; resolve: () => void; fail: () => void }> = []
  const cache = new BlockCache<number>({
    blockSize: 10,
    maxBlocks,
    request: block => ({ range: { start: block.start, end: block.start + 10 } }) as never,
    fetch: (request, signal) =>
      new Promise<RowsResponse<number>>((resolve, reject) => {
        const start = (request.range as { start: number }).start
        signal.addEventListener('abort', () => reject(new Error('aborted')))
        pending.push({
          start,
          resolve: () => resolve({ rows: Array.from({ length: 10 }, (_, i) => start + i) }),
          fail: () => reject(new Error('HTTP 500')),
        })
      }),
  })
  return { cache, pending }
}

module('Data | block cache hold', function () {
  test('loads the blocks of a range outside the view, and resolves when they settle', async function (assert) {
    const { cache, pending } = setup()
    cache.ensure(0, 5)
    let done = false
    const held = cache.hold(20, 40).then(() => (done = true))
    assert.deepEqual(
      pending.map(p => p.start),
      [0, 20, 30],
    )
    // A view change does not abort the held blocks.
    cache.ensure(50, 55)
    assert.strictEqual(cache.blockOf(20)?.state, BlockState.Loading)
    assert.false(cache.blocks.has(0))
    pending.find(p => p.start === 20)?.resolve()
    pending.find(p => p.start === 30)?.fail()
    await held
    assert.true(done)
    assert.strictEqual(cache.rowAt(25), 25)
    assert.strictEqual(cache.blockOf(30)?.state, BlockState.Failed)
  })

  test('waits for a block that the view loads already', async function (assert) {
    const { cache, pending } = setup()
    cache.ensure(0, 5)
    let done = false
    const held = cache.hold(0, 10).then(() => (done = true))
    assert.strictEqual(pending.length, 1)
    await Promise.resolve()
    assert.false(done)
    pending[0]?.resolve()
    await held
    assert.strictEqual(cache.rowAt(3), 3)
  })
})
