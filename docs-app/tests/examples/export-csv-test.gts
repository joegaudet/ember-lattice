import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, find, render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import ExportCsv from 'docs-app/examples/export-csv'

module('Example | export-csv', function (hooks) {
  setupRenderingTest(hooks)

  test('the CSV has the headers and the text that the grid shows', async function (assert) {
    await render(<template><ExportCsv /></template>)
    await click('[data-test-export]')
    const lines = find('[data-test-csv]')!.textContent!.trim().split('\n')
    assert.strictEqual(lines[0], 'Order,Customer,Total')
    assert.strictEqual(lines[1], '1,Ada Lovelace,$120')
    assert.strictEqual(lines.length, 5, 'the header and 4 rows')
    await a11yAudit()
  })
})
