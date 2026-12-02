import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, role } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { BoardHarness, GridHarness, ListHarness, SheetHarness } from '@ember-lattice/test-support'
import EveryCollection from 'docs-app/examples/demos-every-collection'

// A single-choice Joinery toggle group has radio items.
const show = (view: string) => createQuery(ember(), [], role('radio', { name: view })).click()

/** The sheet, once IronCalc loaded in its worker. Row 1 has the headers; order 1 is row 2. */
async function openSheet() {
  await show('Sheet')
  const sheet = SheetHarness.named(ember(), 'Orders')
  await sheet.self.waitFor('visible', { timeout: 15000 })
  return sheet
}

module('Example | demos-every-collection', function (hooks) {
  setupRenderingTest(hooks)

  test('one data set shows as a table, a list, a board and a sheet', async function (assert) {
    await render(<template><EveryCollection /></template>)
    assert.strictEqual(await GridHarness.named(ember(), 'Orders').rowCount(), 24)

    await show('List')
    const list = ListHarness.named(ember(), 'Orders', 'list')
    await assert.harness(list.item('1')).readsAs(/Order\s+1:\s+Ada Lovelace/)
    await show('Board')
    assert.strictEqual((await BoardHarness.named(ember(), 'Orders by status').lanes()).length, 3)

    const sheet = await openSheet()
    assert.strictEqual(await sheet.text('B2'), 'Ada Lovelace')
    // IronCalc in the worker computes the SUM of the 24 totals, in the last row.
    await sheet.scrollTo({ top: 28 * 30 })
    await until(async () => (await sheet.text('D26')) === '$7,092', {
      timeout: 15000,
      message: 'the SUM',
    })
    assert.strictEqual(await sheet.text('D26'), '$7,092')
    await a11yAuditChecked()
  })

  test('an edit in the sheet changes the table', async function (assert) {
    await render(<template><EveryCollection /></template>)
    const sheet = await openSheet()
    await sheet.edit('D2', '999')
    await until(async () => (await sheet.text('D2')) === '$999', { message: 'the new total' })

    await show('Table')
    await assert.harness(GridHarness.named(ember(), 'Orders').cell(0, 'total')).readsAs('$999')
    await a11yAuditChecked()
  })
})
