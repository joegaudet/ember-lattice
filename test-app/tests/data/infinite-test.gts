// The infinite row model on LatticeGrid: blocks, skeleton rows, abort on fast scroll, retry,
// and transactions in place (plan 5.2).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, render, scrollTo, settled, waitUntil } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { InfiniteRowModel } from '@ember-lattice/data'
import PersonColumns from 'test-app/data/person-columns'
import { KeptModel, peopleSource, serverFeatures } from 'test-app/data/fixtures'
import { serverTable } from 'test-app/grid/table-of'

const ROW_H = 32
const SCROLLER = '.lt-scroller'
const nameIn = (ariaRow: number) =>
  find(`.lt-row[aria-rowindex="${ariaRow}"] [data-column-id="name"]`)?.textContent?.trim()

function setup(count: number, options: { blockSize?: number; maxBlocks?: number } = {}) {
  const source = peopleSource(count)
  const kept = new KeptModel(InfiniteRowModel.forGrid({ source, blockSize: 50, ...options }))
  return { source, kept }
}

module('Data | infinite row model', function (hooks) {
  setupRenderingTest(hooks)

  test('shows skeleton rows, then the rows of the first block', async function (assert) {
    const { source, kept } = setup(1000)
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await waitUntil(() => source.pending.length > 0)
    assert.dom('.lt-grid').hasAria('rowcount', '-1', 'the count is not known yet')
    const busy = find('.lt-body .lt-row[aria-rowindex="2"]')
    assert.dom(busy).hasAria('busy', 'true')
    assert
      .dom(busy!.querySelector('.lt-cell'))
      .hasAttribute('data-loading')
      .hasAttribute('role', 'gridcell')
    assert.deepEqual(source.requests[0]?.range, { start: 0, end: 50 })
    assert.true(source.requests[0]?.count, 'the first block asks for the count')

    source.resolveAll()
    await waitUntil(() => nameIn(2) === 'Person 0')
    assert.dom('.lt-grid').hasAria('rowcount', '1001')
    assert.dom('.lt-body .lt-row[aria-rowindex="2"]').doesNotHaveAria('busy')
    assert.strictEqual(nameIn(3), 'Person 1')
    await a11yAuditChecked()
  })

  test('a scroll loads the block in view, and the LRU keeps maxBlocks blocks', async function (assert) {
    const { source, kept } = setup(1000, { maxBlocks: 2 })
    source.auto = true
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const model = kept.model
    await waitUntil(() => nameIn(2) === 'Person 0')
    for (const row of [300, 600, 900]) {
      await scrollTo(SCROLLER, 0, row * ROW_H)
      await waitUntil(() => nameIn(row + 2) === `Person ${row}`)
    }
    await waitUntil(() => model.idle)
    assert.true(model.cache.blocks.size <= 2, `the cache has ${model.cache.blocks.size} blocks`)
    assert.false(model.cache.blocks.has(0), 'the first block is evicted')
    await a11yAuditChecked()
  })

  test('a fast scroll aborts the blocks that leave the view', async function (assert) {
    const { source, kept } = setup(5000)
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await waitUntil(() => source.pending.length > 0)
    source.resolveAll()
    await waitUntil(() => nameIn(2) === 'Person 0')
    for (const row of [1000, 2000, 3000, 4000]) {
      await scrollTo(SCROLLER, 0, row * ROW_H)
      await waitUntil(() => source.requests.some(r => 'start' in r.range && r.range.start >= row))
    }
    assert.true(source.aborted >= 3, `${source.aborted} requests were aborted`)
    source.resolveAll()
    await waitUntil(() => nameIn(4002) === 'Person 4000')
    assert.dom('.lt-body .lt-row[aria-busy]').doesNotExist('no skeleton rows stay in view')
    await a11yAuditChecked()
  })

  test('a failed block shows failed rows, and retryFailed loads it again', async function (assert) {
    const { source, kept } = setup(200)
    source.auto = true
    source.failures = 1
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const model = kept.model
    await waitUntil(() => find('.lt-body .lt-row[data-failed]'))
    assert
      .dom('.lt-body .lt-row[aria-rowindex="2"]')
      .hasAttribute('data-failed')
      .doesNotHaveAria('busy')
    model.retryFailed()
    await waitUntil(() => nameIn(2) === 'Person 0')
    assert.dom('.lt-body .lt-row[data-failed]').doesNotExist()
    await a11yAuditChecked()
  })

  test('a sort on a header sends a new request and shows the new order', async function (assert) {
    const host = LatticeGrid.stateHost()
    const { source, kept } = setup(300)
    source.auto = true
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @stateHost={{host}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await waitUntil(() => nameIn(2) === 'Person 0')
    serverTable(host).setSorting([{ id: 'salary', desc: true }])
    await waitUntil(() => nameIn(2) === 'Person 299')
    assert.deepEqual(source.requests.at(-1)?.sort, [{ column: 'salary', dir: 'desc' }])
    await a11yAuditChecked()
  })

  test('transactions update the rows in place', async function (assert) {
    const { source, kept } = setup(100)
    source.auto = true
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const model = kept.model
    await waitUntil(() => nameIn(3) === 'Person 1')
    const row = find('.lt-body .lt-row[aria-rowindex="3"]')
    model.applyTransaction({ v: 1, update: [{ id: 1, name: 'Ada', team: 'red', salary: 1 }] })
    await settled()
    assert.strictEqual(nameIn(3), 'Ada')
    assert.strictEqual(find('.lt-body .lt-row[aria-rowindex="3"]'), row, 'the same row element')

    const a = model.applyTransactionAsync({
      v: 1,
      update: [{ id: 2, name: 'Bo', team: 'red', salary: 1 }],
    })
    const b = model.applyTransactionAsync({
      v: 1,
      update: [{ id: 3, name: 'Cy', team: 'red', salary: 1 }],
    })
    assert.strictEqual(nameIn(4), 'Person 2', 'async transactions wait for the frame')
    await Promise.all([a, b])
    await settled()
    assert.deepEqual([nameIn(4), nameIn(5)], ['Bo', 'Cy'])
    assert.strictEqual(findAll('.lt-body .lt-row[aria-busy]').length, 0)
    await a11yAuditChecked()
  })
})
