// The cell context menu: a Joinery ContextMenu in the `contextMenu` block of the Grid.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  click,
  find,
  findAll,
  focus,
  render,
  triggerEvent,
  triggerKeyEvent,
} from '@ember/test-helpers'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridContextMenu } from '@ember-lattice/ui'
import { makeOrders } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

const cell = (row: number, column: string) =>
  `.lt-body .lt-row[data-row-id="o${row}"] > [data-column-id="${column}"]`

const item = (label: string) => {
  const found = findAll('[role^="menuitem"]').find(el => el.textContent?.trim() === label)
  if (!found) throw new Error(`no menu item "${label}"`)
  return found
}

/** A stand-in for `navigator.clipboard`: the tests have no clipboard permission. */
function fakeClipboard(text = '') {
  const own = Object.getOwnPropertyDescriptor(navigator, 'clipboard')
  const fake = {
    written: [] as string[],
    writeText: (value: string) => {
      fake.written.push(value)
      return Promise.resolve()
    },
    readText: () => Promise.resolve(text),
  }
  Object.defineProperty(navigator, 'clipboard', { value: fake, configurable: true })
  const restore = () => {
    if (own) Object.defineProperty(navigator, 'clipboard', own)
    else Reflect.deleteProperty(navigator, 'clipboard')
  }
  return { fake, restore }
}

module('UI | context menu', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('a right click opens the menu; Copy and Copy with headers write TSV', async function (assert) {
    const table = makeOrders(5)
    const { fake, restore } = fakeClipboard()
    try {
      await render(
        <template>
          <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}}>
            <:contextMenu as |menu|><GridContextMenu @menu={{menu}} /></:contextMenu>
          </LatticeGrid>
        </template>,
      )
      await triggerEvent(cell(1, 'customer'), 'contextmenu', { clientX: 20, clientY: 60 })
      assert.dom('[role="menu"]').exists('the menu is open')
      assert.notOk(find('[role="menu"]')!.closest('[role="grid"]'), 'outside the grid')
      assert.deepEqual(
        findAll('[role^="menuitem"]').map(el => el.textContent?.trim()),
        [
          'Copy',
          'Copy with headers',
          'Paste',
          'Pin to start',
          'Pin to end',
          'No pin',
          'Group by Customer',
        ],
      )
      await a11yAuditChecked()
      await click(item('Copy'))
      assert.dom('[role="menu"]').doesNotExist('it closes')
      await triggerEvent(cell(1, 'customer'), 'contextmenu', { clientX: 20, clientY: 60 })
      await click(item('Copy with headers'))
      assert.deepEqual(fake.written, ['Ben', 'Customer\nBen'])
    } finally {
      restore()
    }
  })

  test('Shift+F10 opens it on the active cell; the items pin and group its column', async function (assert) {
    const table = makeOrders(5)
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}}>
          <:contextMenu as |menu|>
            <GridContextMenu @menu={{menu}}>
              <:export as |m|><m.Item>Export CSV</m.Item></:export>
            </GridContextMenu>
          </:contextMenu>
        </LatticeGrid>
      </template>,
    )
    await focus(cell(0, 'amount'))
    await triggerKeyEvent(cell(0, 'amount'), 'keydown', 'F10', { shiftKey: true })
    assert.dom('[role="menu"]').exists()
    assert.ok(item('Export CSV'), 'the export slot')
    await click(item('Pin to end'))
    assert.strictEqual(table.getColumn('amount')!.getIsPinned(), 'end')
    await triggerKeyEvent(cell(0, 'amount'), 'keydown', 'ContextMenu')
    await click(item('Group by Amount'))
    assert.deepEqual(table.atoms.grouping.get(), ['amount'])
    await a11yAuditChecked()
  })
})
