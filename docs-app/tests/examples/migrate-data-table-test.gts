import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import MigrateDataTable from 'docs-app/examples/migrate-data-table'

module('Example | migrate-data-table', function (hooks) {
  setupRenderingTest(hooks)

  test('pages of 10 rows, as the data table had, in a virtual grid', async function (assert) {
    await render(<template><MigrateDataTable /></template>)
    assert.dom('[data-test-page]').hasText('Page 1 of 5')
    assert.dom('.lt-grid').hasAria('rowcount', '11')
    await click('[data-test-next]')
    assert.dom('[data-test-page]').hasText('Page 2 of 5')
    assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="id"]').hasText('11')
    await a11yAudit()
  })
})
