import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, role } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import EditingCopyGuard from 'docs-app/examples/editing-copy-guard'

/** Waits until an async check of a harness gives true. */
async function until(check: () => Promise<boolean>, timeout = 5000) {
  const end = Date.now() + timeout
  while (!(await check())) {
    if (Date.now() > end) throw new Error('until: timed out')
    await new Promise(resolve => setTimeout(resolve, 50))
  }
}

const status = () => createQuery(ember(), [], role('status', { name: 'Last refused copy' }))

module('Example | editing-copy-guard', function (hooks) {
  setupRenderingTest(hooks)

  test('a copy of rows that are not loaded is refused; the next copy has all rows', async function (assert) {
    await render(<template><EditingCopyGuard /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    await until(async () => (await grid.rowCount()) === 500)
    await grid.cell(0, 'customer').focus()
    await grid.press('a', { ctrlKey: true })
    assert.deepEqual(await grid.tryCopy(), { refused: 'notLoaded' })
    assert.strictEqual(
      await grid.liveMessage(),
      'Copy refused: some rows are not loaded. Copy again when they load.',
    )
    assert.strictEqual((await status().text()).replace(/\s+/g, ' '), 'Last refused copy: notLoaded')
    await a11yAuditChecked()

    let copied = await grid.tryCopy()
    await until(async () => {
      copied = await grid.tryCopy()
      return 'text' in copied
    })
    const lines = 'text' in copied ? copied.text.split('\n') : []
    assert.strictEqual(lines.length, 500, 'all 500 rows')
    await a11yAuditChecked()
  })
})
