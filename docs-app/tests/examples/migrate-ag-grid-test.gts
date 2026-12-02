import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import MigrateAgGrid from 'docs-app/examples/migrate-ag-grid'

// The example shows no grid: only the request and the reply, as JSON.
const json = async (id: string) => JSON.parse(await createQuery(ember(), [], testId(id)).text())

module('Example | migrate-ag-grid', function (hooks) {
  setupRenderingTest(hooks)

  test('an AG Grid SSRM request becomes a Lattice request, and the reply goes back', async function (assert) {
    await render(<template><MigrateAgGrid /></template>)
    const request = await json('request')
    assert.strictEqual(request.v, 1)
    assert.deepEqual(request.range, { start: 0, end: 3 })
    assert.deepEqual(request.sort, [{ column: 'total', dir: 'desc' }])
    assert.strictEqual(request.filter.op, 'and', 'the two column filters, in one tree')

    const reply = await json('reply')
    assert.strictEqual(reply.rowData.length, 3)
    for (const row of reply.rowData) {
      assert.true(['North', 'South'].includes(row.region) && row.total > 300)
    }
    await a11yAuditChecked()
  })
})
