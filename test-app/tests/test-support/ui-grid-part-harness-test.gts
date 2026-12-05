// The harnesses of the UI parts in a grid: the context menu and the editable header.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import {
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { EditableHeader, GridContextMenu } from '@ember-lattice/ui'
import { ContextMenuHarness, EditableHeaderHarness, GridHarness } from '@ember-lattice/test-support'
import OrderColumns from 'test-app/ui/order-columns'
import { features as orderFeatures, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { orderTable } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from '../ui/page-surface.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

module('test-support | grid part harnesses', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('ContextMenuHarness opens on a cell and with Shift+F10, and chooses an item', async function (assert) {
    const rows = orderRows(5)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{orderFeatures}}
          @tableOptions={{orderOptions}}
          @stateHost={{host}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:contextMenu as |menu|>
            <GridContextMenu @menu={{menu}} />
          </:contextMenu>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const grid = GridHarness.named(ember(), 'Orders')
    const menu = new ContextMenuHarness(ember())
    assert.false(await menu.isOpen())
    await menu.openOn(grid.cell(2, 'city'))
    assert.true(await menu.isOpen())
    assert.false(await menu.isInGrid())
    assert.true((await menu.items()).includes('Group by City'))
    await menu.choose('Pin to start')
    assert.strictEqual(table.getColumn('city')!.getIsPinned(), 'start')
    await grid.cell(0, 'amount').focus()
    await menu.openWithKeys(grid)
    await menu.choose('Group by Amount')
    assert.deepEqual(table.atoms.grouping.get(), ['amount'])
    await a11yAuditChecked()
  })

  test('EditableHeaderHarness renames with Enter and keeps the name with Escape', async function (assert) {
    const renames: string[] = []
    const onRename = (id: string, name: string) => renames.push(`${id}=${name}`)
    const columns: Array<ColumnDef<typeof features, { name: string }>> = [
      {
        id: 'name',
        header: 'Name',
        accessorKey: 'name',
        meta: { lattice: { headerLabel: EditableHeader }, latticeUi: { onRename } },
      },
    ]
    const table = constructTable({ features, columns, data: [{ name: 'Ada' }] })
    await render(<template><LatticeGrid @table={{table}} @label="People" /></template>)
    const header = EditableHeaderHarness.named(
      ember(),
      'Name',
      GridHarness.named(ember(), 'People'),
    )
    assert.false(await header.isEditing())
    await header.openWithKey('Enter')
    assert.true(await header.isEditing())
    await header.type('Given name')
    await header.cancel()
    assert.deepEqual(renames, [], 'Escape keeps the name')
    await header.openWithKey(' ')
    await header.type('Given name')
    await header.commit()
    assert.deepEqual(renames, ['name=Given name'])
    assert.true(await header.isButtonFocused())
    await a11yAuditChecked()
  })
})
