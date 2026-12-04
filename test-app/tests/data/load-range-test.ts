// GridRowModel.loadRange (ADR 0028): the grid asks a row model to load the rows of a range, for
// example after a refused copy. The promise resolves when each row is loaded or failed. The
// rows stay in the cache after a scroll, also above `maxBlocks`, until the next loadRange.
import { module, test } from 'qunit'
import { settled } from '@ember/test-helpers'
import { InfiniteRowModel, ServerRowModel } from '@ember-lattice/data'
import { makeServerTable, peopleSource } from 'test-app/data/fixtures'

const flush = () => new Promise<void>(resolve => queueMicrotask(resolve))

module('Data | loadRange', function () {
  test('the infinite model loads the blocks of the range and keeps them', async function (assert) {
    const source = peopleSource(300)
    const model = new InfiniteRowModel({
      source,
      table: makeServerTable(),
      blockSize: 50,
      maxBlocks: 2,
    })
    const done = model.loadRange(0, 300)
    assert.strictEqual(source.pending.length, 6, 'one request for each block')
    let resolved = false
    void done.then(() => (resolved = true))
    await flush()
    assert.false(resolved, 'the promise waits for the rows')
    source.resolveAll()
    await done
    assert.strictEqual(model.rowAt(299)?.original.name, 'Person 299')
    model.setRange(0, 10)
    await flush()
    await settled()
    assert.strictEqual(model.rowAt(299)?.original.name, 'Person 299', 'a scroll keeps the rows')
    assert.strictEqual(model.rowAt(0)?.original.name, 'Person 0')
  })

  test('a failed block resolves the promise, and failedAt says so', async function (assert) {
    const source = peopleSource(100)
    source.failures = 1
    const model = new InfiniteRowModel({ source, table: makeServerTable(), blockSize: 50 })
    const done = model.loadRange(0, 100)
    source.resolveAll()
    await done
    assert.true(model.failedAt(0), 'the first block failed')
    assert.strictEqual(model.rowAt(50)?.original.name, 'Person 50')
  })

  test('the server model loads a range of display indexes', async function (assert) {
    const source = peopleSource(120)
    source.auto = true
    const model = new ServerRowModel({
      source,
      table: makeServerTable(),
      blockSize: 50,
      maxBlocks: 1,
    })
    await model.loadRange(0, 120)
    assert.strictEqual(model.rowAt(119)?.original.name, 'Person 119')
    assert.strictEqual(model.rowAt(0)?.original.name, 'Person 0')
  })
})
