// Pivot end to end: the columns panel writes the pivot state, and the grid shows the client pivot
// result through `pivotView`, a table for `<LatticeGrid @table>`.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { ColumnsPanel, pivotView } from '@ember-lattice/ui'
import { ColumnsPanelHarness, GridHarness } from '@ember-lattice/test-support'
import { makePivotOrders } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

/** The grid. With row groups (in pivot mode) it is a treegrid. */
async function grid(): Promise<GridHarness> {
  const tree = GridHarness.named(ember(), 'Orders', [], 'treegrid')
  return (await tree.count()) > 0 ? tree : GridHarness.named(ember(), 'Orders')
}
const headers = async () => (await grid()).headers().map(header => header.text())
/** The cells of a column, from the top body row down. */
async function columnText(id: string): Promise<string[]> {
  const harness = await grid()
  const rows = (await harness.renderedRowIndexes()).length
  const cells: string[] = []
  for (let row = 0; row < rows; row++) cells.push(await harness.cell(row, id).text())
  return cells
}

module('UI | pivot in the grid', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('pivot mode on: the grid shows the pivot result columns and rows; off: the source', async function (assert) {
    const table = makePivotOrders(8)
    await render(
      <template>
        <ColumnsPanel @table={{table}} />
        <div style="block-size: 400px; display: grid">
          <LatticeGrid @table={{pivotView table}} @label="Orders" @rowHeight={{32}} />
        </div>
      </template>,
    )
    const panel = new ColumnsPanelHarness(ember())
    assert.true((await headers()).includes('SKU'), 'pivot mode off: the source columns')
    await panel.item('City').press('G', { altKey: true })
    await panel.item('Amount').press('V', { altKey: true })
    await panel.item('Customer').press('P', { altKey: true })
    await panel.togglePivotMode()
    assert.false((await headers()).includes('SKU'), 'pivot mode on: no source columns')
    for (const h of ['City', 'Ada', 'Eve', 'sum(amount)']) {
      assert.true((await headers()).includes(h), `the pivot header ${h}`)
    }
    assert.deepEqual(await columnText('city'), ['Lima', 'Oslo', 'Paris', ''], 'a row for each city')
    assert.deepEqual(await columnText('["Ben","sum(amount)"]'), ['', '', '10', ''])
    assert.deepEqual(await columnText('["Ada","sum(amount)"]'), ['', '0', '50', ''])
    await panel.zone('Values').chip('Amount').setShowAs('percentOfColumnTotal')
    assert.deepEqual(
      await columnText('["Ada","sum(amount)"]'),
      ['', '0', '1', ''],
      'the grid follows the show-as mode',
    )
    assert.strictEqual(await (await grid()).count(), 1, 'the grid is there')
    await a11yAuditChecked()
    await panel.togglePivotMode()
    assert.true((await headers()).includes('SKU'), 'pivot mode off again: the source columns')
    await a11yAuditChecked()
  })
})
