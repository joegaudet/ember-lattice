import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { find, render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import MigrateAgGrid from 'docs-app/examples/migrate-ag-grid'

const json = (selector: string) => JSON.parse(find(selector)!.textContent!)

module('Example | migrate-ag-grid', function (hooks) {
  setupRenderingTest(hooks)

  test('an AG Grid SSRM request becomes a Lattice request, and the reply goes back', async function (assert) {
    await render(<template><MigrateAgGrid /></template>)
    const request = json('[data-test-request]')
    assert.strictEqual(request.v, 1)
    assert.deepEqual(request.range, { start: 0, end: 3 })
    assert.deepEqual(request.sort, [{ column: 'total', dir: 'desc' }])
    assert.strictEqual(request.filter.op, 'and', 'the two column filters, in one tree')

    const reply = json('[data-test-reply]')
    assert.strictEqual(reply.rowData.length, 3)
    for (const row of reply.rowData) {
      assert.true(['North', 'South'].includes(row.region) && row.total > 300)
    }
    await a11yAudit()
  })
})
