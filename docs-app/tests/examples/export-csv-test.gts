import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, role, text } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import ExportCsv from 'docs-app/examples/export-csv'

module('Example | export-csv', function (hooks) {
  setupRenderingTest(hooks)

  test('the CSV has the headers and the text that the grid shows', async function (assert) {
    await render(<template><ExportCsv /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    await createQuery(ember(), [], role('button', { name: 'Export CSV' })).click()
    // The CSV output starts with the header line.
    const csv = await createQuery(ember(), [], text(/^Order,Customer,Total/)).text()
    const lines = csv.trim().split('\n')
    assert.strictEqual(lines[0], 'Order,Customer,Total')
    assert.strictEqual(lines[1], '1,Ada Lovelace,$120')
    const shown = [await grid.cell(0, 'customer').text(), await grid.cell(0, 'total').text()]
    assert.deepEqual(shown, ['Ada Lovelace', '$120'], 'the text that the grid shows')
    assert.strictEqual(lines.length, (await grid.rowCount()) + 1, 'the header and one line a row')
    assert.strictEqual(lines.length, 5, 'the header and 4 rows')
    await a11yAuditChecked()
  })
})
