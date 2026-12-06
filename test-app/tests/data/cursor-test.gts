// Cursor (keyset) paging in two directions: for lists that start in the middle, such as a chat
// that opens at the last read message (plan 5.2, decision 18).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, render, scrollTo, settled, waitUntil } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { CursorRowModel } from '@ember-lattice/data'
import PersonColumns from 'test-app/data/person-columns'
import { KeptModel, peopleSource, serverFeatures } from 'test-app/data/fixtures'

const ROW_H = 32
const SCROLLER = '.lt-scroller'
const nameIn = (ariaRow: number) =>
  find(`.lt-row[aria-rowindex="${ariaRow}"] [data-column-id="name"]`)?.textContent?.trim()

module('Data | cursor row model', function (hooks) {
  setupRenderingTest(hooks)

  test('loads after and before an anchor cursor', async function (assert) {
    const source = peopleSource(200)
    source.auto = true
    // The reference cursor is the JSON tuple of the sort values: here, the key.
    const kept = new KeptModel(
      CursorRowModel.forGrid({ source, blockSize: 20, start: { after: '[99]' } }),
    )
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
    // The grid has no scroll anchor (the list surface has one), so the view stays at the top
    // and the blocks before the anchor load until the first row.
    await waitUntil(() => model.prepended === 100 && model.idle)
    assert.deepEqual(source.requests[0]?.range, { after: '[99]', limit: 20 })
    assert.deepEqual(source.requests[1]?.range, { before: '[100]', limit: 20 })
    assert.deepEqual(source.requests[2]?.range, { before: '[80]', limit: 20 })
    assert.strictEqual(nameIn(2), 'Person 0')
    assert.dom('.lt-grid').hasAria('rowcount', '-1', 'rows after the last block can come')

    await scrollTo(SCROLLER, 0, 110 * ROW_H)
    await waitUntil(() => model.idle && model.rowAt(130) !== undefined)
    assert.deepEqual(source.requests.at(-1)?.range, { after: '[119]', limit: 20 })
    await a11yAuditChecked()
  })

  test('an add at the end of a list with no more rows appends the row', async function (assert) {
    const source = peopleSource(5)
    source.auto = true
    const kept = new KeptModel(CursorRowModel.forGrid({ source, blockSize: 20 }))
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
    await waitUntil(() => nameIn(6) === 'Person 4')
    assert.dom('.lt-grid').hasAria('rowcount', '6', 'both ends are known')
    model.applyTransaction({ v: 1, add: [{ id: 5, name: 'New', team: 'red', salary: 1 }] })
    await settled()
    assert.strictEqual(nameIn(7), 'New')
    assert.dom('.lt-grid').hasAria('rowcount', '7')
    await a11yAuditChecked()
  })

  test('a scroll to the end with a small maxBlocks shows every row', async function (assert) {
    const source = peopleSource(100)
    source.auto = true
    const kept = new KeptModel(CursorRowModel.forGrid({ source, blockSize: 20, maxBlocks: 2 }))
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
    for (let i = 0; i < 6 && model.rowCount === null; i++) {
      await scrollTo(SCROLLER, 0, 200 * ROW_H)
      await waitUntil(() => model.idle)
    }
    await scrollTo(SCROLLER, 0, 200 * ROW_H)
    await waitUntil(() => nameIn(101) === 'Person 99')
    assert.dom('.lt-grid').hasAria('rowcount', '101')
    const after = source.requests.filter(r => 'limit' in r.range).length
    assert.true(after <= 5, `${after} requests`)
    await a11yAuditChecked()
  })
})
