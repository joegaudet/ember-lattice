// The block machine (decision 20): idle → loading → loaded → stale → reloading, and failed with retry.
import { module, test } from 'qunit'
import { Block, BlockState } from '@ember-lattice/data'

module('Data | block machine', function () {
  test('walks idle, loading, loaded, stale, reloading and loaded', function (assert) {
    const block = new Block<number>(0, 0)
    assert.strictEqual(block.state, BlockState.Idle)
    assert.ok(block.begin(), 'a load starts from idle')
    assert.strictEqual(block.state, BlockState.Loading)
    assert.strictEqual(block.begin(), null, 'no second load while one is in flight')
    block.finish({ rows: [1, 2] })
    assert.strictEqual(block.state, BlockState.Loaded)
    block.invalidate()
    assert.strictEqual(block.state, BlockState.Stale)
    assert.deepEqual(block.rows, [1, 2], 'a stale block keeps its rows')
    block.begin()
    assert.strictEqual(block.state, BlockState.Reloading)
    block.finish({ rows: [3] })
    assert.deepEqual([block.state, block.rows], [BlockState.Loaded, [3]])
  })

  test('fails, and retries from failed', function (assert) {
    const block = new Block<number>(0, 0)
    block.begin()
    block.failWith(new Error('boom'))
    assert.strictEqual(block.state, BlockState.Failed)
    assert.ok(block.begin(), 'retry')
    assert.strictEqual(block.state, BlockState.Loading)
  })

  test('an abort sends a loading block back to idle and aborts its signal', function (assert) {
    const block = new Block<number>(0, 0)
    const signal = block.begin()!
    block.abort()
    assert.true(signal.aborted)
    assert.strictEqual(block.state, BlockState.Idle)
  })
})
