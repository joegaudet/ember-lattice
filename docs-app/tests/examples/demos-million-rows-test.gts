import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, role, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import MillionRows from 'docs-app/examples/demos-million-rows'

const toggle = (name: string) => createQuery(ember(), [], role('switch', { name }))
const updates = async () =>
  Number((await createQuery(ember(), [], testId('updates')).text()).replace(/\D/g, ''))

module('Example | demos-million-rows', function (hooks) {
  setupRenderingTest(hooks)

  test('the worker groups the rows, and the prices tick until you pause them', async function (assert) {
    await render(<template><MillionRows @rows={{4000}} /></template>)
    // A grid with server groups is a treegrid. The groups sort A to Z: East, North, South, West.
    const grid = GridHarness.named(ember(), 'Trades', [], 'treegrid')
    const north = grid.cell(1, 'region')
    await north.self.waitFor('visible', { timeout: 15000 })
    await assert.harness(north).readsAs('North (1000)')
    await assert
      .harness(createQuery(ember(), [], testId('server')))
      .readsAs(/4,000 rows in the worker/)

    await north.toggleGroup()
    const desk = grid.cell(2, 'region')
    await desk.self.waitFor('visible', { timeout: 5000 })
    await assert.harness(desk).readsAs(/^Desk 1 /)
    await desk.toggleGroup()
    await grid.cell(3, 'price').self.waitFor('visible', { timeout: 5000 })
    assert.strictEqual(await grid.cell(3, 'price').level(), 3)

    // The server pushes new prices for the rows that it sent.
    await until(async () => (await updates()) > 0, { message: 'a price update' })
    await toggle('Live prices').click()
    assert.false(await toggle('Live prices').isChecked(), 'the switch pauses the prices')
    await a11yAuditChecked()
  })

  test('the pivot puts a column under each side', async function (assert) {
    await render(<template><MillionRows @rows={{4000}} /></template>)
    const grid = GridHarness.named(ember(), 'Trades', [], 'treegrid')
    await grid.cell(0, 'region').self.waitFor('visible', { timeout: 15000 })
    await toggle('Pivot by side').click()
    assert.true(await toggle('Pivot by side').isChecked())

    const pivot = GridHarness.named(ember(), 'Trades by side', [], 'treegrid')
    await pivot.header('Buy').self.waitFor('visible', { timeout: 5000 })
    await assert.harness(pivot.header('Sell')).isPresent()
    await a11yAuditChecked()
  })
})
