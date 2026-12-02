import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, find, findAll, render, waitUntil } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import RowsGrouping from 'docs-app/examples/rows-grouping'

const groupRow = (label: string) =>
  findAll('.lt-body .lt-row').find(r =>
    r.querySelector('.lt-group-label')?.textContent?.trim().startsWith(label),
  )

module('Example | rows-grouping', function (hooks) {
  setupRenderingTest(hooks)

  test('a treegrid of regions, with sums, and groups that expand', async function (assert) {
    await render(<template><RowsGrouping /></template>)
    await waitUntil(() => groupRow('North'), { timeout: 5000 })
    assert.dom('.lt-grid').hasAttribute('role', 'treegrid')
    const north = groupRow('North')!
    assert.dom(north).hasAria('level', '1').hasAria('expanded', 'false')
    assert.dom(north.querySelector('.lt-group-label')).hasText('North (12)')

    await click(north.querySelector('.lt-group-toggle')!)
    await waitUntil(() => find('.lt-row[aria-level="2"]'), { timeout: 5000 })
    assert.dom(groupRow('North')).hasAria('expanded', 'true')
    assert.dom('.lt-row[aria-level="2"]').exists()
    await a11yAudit()
  })
})
