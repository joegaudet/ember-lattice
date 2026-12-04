import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import EditingCopyGuard from 'docs-app/examples/editing-copy-guard'

module('Example | editing-copy-guard', function (hooks) {
  setupRenderingTest(hooks)

  test('a copy over rows that are not loaded is refused, then succeeds after the load', async function (assert) {
    await render(<template><EditingCopyGuard /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const status = createQuery(ember(), [], testId('copy-status'))
    const first = grid.cell(0, 'id')
    await until(async () => (await first.self.count()) === 1 && (await first.text()) === '1', {
      message: 'the first row',
    })
    await first.focus()
    await grid.press('a', { ctrlKey: true })
    const refused = await grid.copy()
    assert.strictEqual(refused.refused, 'notLoaded')
    assert.strictEqual(
      await grid.liveMessage(),
      'Copy refused: some rows are not loaded. Copy again when they load.',
    )
    await assert.harness(status).readsAs(/Refused: notLoaded/)

    let copied = refused
    await until(
      async () => {
        copied = await grid.copy()
        return copied.refused === undefined
      },
      { message: 'a copy after the load', timeout: 10_000 },
    )
    assert.strictEqual(copied.text.split('\n').length, 2000)
    await assert.harness(status).readsAs('Copied 2,000 rows.')
    await a11yAuditChecked()
  })
})
