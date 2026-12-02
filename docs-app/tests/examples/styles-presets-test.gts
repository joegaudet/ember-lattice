import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, label, role } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import StylesPresets from 'docs-app/examples/styles-presets'

// A single ToggleGroup gives each item the radio role.
const pick = (name: string) => createQuery(ember(), [], role('radio', { name })).click()

module('Example | styles-presets', function (hooks) {
  setupRenderingTest(hooks)

  test('the density changes the row height; borders and zebra are attributes', async function (assert) {
    await render(<template><StylesPresets /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    assert.strictEqual(await grid.self.attribute('data-lt-density'), 'normal')
    assert.strictEqual(await grid.self.attribute('data-lt-borders'), 'rows')
    assert.strictEqual(await grid.rowHeight(1), 32)

    await pick('Compact')
    assert.strictEqual(await grid.self.attribute('data-lt-density'), 'compact')
    // The virtualizer moves the second row up to the new row height.
    await until(async () => (await grid.rowOffset(1)) === 28, { message: 'the compact row' })
    assert.strictEqual(await grid.rowOffset(1), 28)
    assert.strictEqual(await grid.rowHeight(1), 28)

    await pick('Cells')
    assert.strictEqual(await grid.self.attribute('data-lt-borders'), 'cells')
    await createQuery(ember(), [], label('Zebra')).click()
    assert.notStrictEqual(await grid.self.attribute('data-lt-zebra'), null)
    await a11yAuditChecked()
  })
})
