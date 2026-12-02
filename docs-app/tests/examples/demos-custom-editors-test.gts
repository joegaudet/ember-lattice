import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { CellEditorHarness, GridHarness } from '@ember-lattice/test-support'
import CustomEditors from 'docs-app/examples/demos-custom-editors'

module('Example | demos-custom-editors', function (hooks) {
  setupRenderingTest(hooks)

  test('a click opens the combobox editor; Enter picks; Enter saves the badge', async function (assert) {
    const grid = GridHarness.named(ember(), 'Tasks')
    const editor = CellEditorHarness.named(ember(), 'Tasks')
    await render(<template><CustomEditors /></template>)
    assert.strictEqual(await grid.cell(0, 'status').text(), 'To do', 'a badge shows the status')
    const owner = (await grid.cell(0, 'owner').text()).replace(/\s+/g, ' ').trim()
    assert.strictEqual(owner, 'AL Ada Lovelace', 'an avatar and a name')
    await grid.cell(0, 'status').click()
    assert.true(await editor.isOpen(), 'a click opens the editor')
    assert.true(await editor.hasFocus(), 'the focus is in the combobox input')
    await editor.fill('Blo')
    await editor.press('Enter')
    assert.true(await editor.isOpen(), 'the first Enter picks the item')
    await editor.press('Enter')
    assert.false(await editor.isOpen(), 'the second Enter saves')
    assert.strictEqual(await grid.cell(0, 'status').text(), 'Blocked')
    await a11yAuditChecked()
  })

  test('the due date opens a calendar under the cell; Enter on a day saves it', async function (assert) {
    const grid = GridHarness.named(ember(), 'Tasks')
    const editor = CellEditorHarness.named(ember(), 'Tasks')
    await render(<template><CustomEditors /></template>)
    await grid.cell(0, 'due').click()
    assert.strictEqual(await editor.mode(), 'popup')
    await editor.clickControl(/December 24/)
    await editor.press('Enter')
    assert.false(await editor.isOpen())
    assert.strictEqual(await grid.cell(0, 'due').text(), '2026-12-24')
    await a11yAuditChecked()
  })
})
