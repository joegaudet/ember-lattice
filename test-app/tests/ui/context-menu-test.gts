// The cell context menu: a Joinery ContextMenu in the `contextMenu` block of the Grid.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridContextMenu } from '@ember-lattice/ui'
import { ContextMenuHarness, GridHarness } from '@ember-lattice/test-support'
import { makeOrders } from 'test-app/ui/fixtures'
import { makeEditTable } from 'test-app/editing/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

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
      const grid = GridHarness.named(ember(), 'Orders')
      const menu = new ContextMenuHarness(ember())
      await menu.openOn(grid.cell(1, 'customer'))
      assert.true(await menu.isOpen(), 'the menu is open')
      assert.false(await menu.isInGrid(), 'outside the grid')
      assert.deepEqual(await menu.items(), [
        'Copy',
        'Copy with headers',
        'Paste',
        'Pin to start',
        'Pin to end',
        'No pin',
        'Group by Customer',
      ])
      await a11yAuditChecked()
      await menu.choose('Copy')
      assert.false(await menu.isOpen(), 'it closes')
      await menu.openOn(grid.cell(1, 'customer'))
      await menu.choose('Copy with headers')
      assert.deepEqual(fake.written, ['Ben', 'Customer\nBen'])
      await a11yAuditChecked()
    } finally {
      restore()
    }
  })

  test('Copy writes nothing when the grid refuses the copy, and the grid announces it', async function (assert) {
    const { table } = makeEditTable(5)
    const { fake, restore } = fakeClipboard()
    try {
      await render(
        <template>
          <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @copyLimit={{1}}>
            <:contextMenu as |menu|><GridContextMenu @menu={{menu}} /></:contextMenu>
          </LatticeGrid>
        </template>,
      )
      const grid = GridHarness.named(ember(), 'Items')
      const menu = new ContextMenuHarness(ember())
      await grid.cell(1, 'name').focus()
      await grid.press('ArrowDown', { shiftKey: true })
      await grid.press('F10', { shiftKey: true })
      await menu.choose('Copy')
      assert.deepEqual(fake.written, [], 'nothing is written')
      assert.strictEqual(
        await grid.liveMessage(),
        'Copy refused: the selection has more than 1 cells.',
      )
      await a11yAuditChecked()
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
    const grid = GridHarness.named(ember(), 'Orders')
    const menu = new ContextMenuHarness(ember())
    await grid.cell(0, 'amount').focus()
    await menu.openWithKeys(grid)
    assert.true(await menu.isOpen())
    assert.true((await menu.items()).includes('Export CSV'), 'the export slot')
    await menu.choose('Pin to end')
    assert.strictEqual(table.getColumn('amount')!.getIsPinned(), 'end')
    await grid.press('ContextMenu')
    await menu.choose('Group by Amount')
    assert.deepEqual(table.atoms.grouping.get(), ['amount'])
    await a11yAuditChecked()
  })
})
