import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness, GridHarness } from '@ember-lattice/test-support'
import DataInfinite from 'docs-app/examples/data-infinite'

module('Example | data-infinite', function (hooks) {
  setupRenderingTest(hooks)

  test('blocks of 100 rows load as the grid scrolls', async function (assert) {
    await render(<template><DataInfinite /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const requests = createQuery(ember(), [], testId('requests'))
    const first = grid.cell(0, 'id')
    await until(async () => (await first.self.count()) === 1 && (await first.text()) === '1', {
      message: 'the first row',
    })
    assert.strictEqual(await grid.rowCount(), 10000, 'the count comes from the source')
    await assert.harness(requests).readsAs(/rows 0 to 100/)

    await grid.scrollToRow(5000, { timeout: 5000 })
    await until(async () => (await requests.text()).includes('rows 5000'), {
      message: 'the request for rows 5000',
    })
    await assert.harness(requests).readsAs(/rows 5000 to 5100/)
    await a11yAuditChecked()
  })

  test('Shift+click extends a cell range across the blocks', async function (assert) {
    await render(<template><DataInfinite /></template>)
    const grid = GridEditHarness.named(ember(), 'Orders')
    const first = grid.cell(0, 'id')
    await until(async () => (await first.self.count()) === 1 && (await first.text()) === '1', {
      message: 'the first row',
    })
    await first.click()
    await grid.scrollToRow(450, { timeout: 5000 })
    await until(async () => (await grid.cell(450, 'total').self.count()) === 1, {
      message: 'row 450',
    })
    await grid.mouseDown(450, 'total', { shiftKey: true })
    assert.true(await grid.cell(450, 'total').isInRange(), 'the range reaches row 450')
    assert.true(await grid.cell(450, 'customer').isInRange(), 'and the columns between')
    await a11yAuditChecked()
  })
})
