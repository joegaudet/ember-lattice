// Group filter: the filter of a group column is the filter of one of its source columns.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { constructTable, filterFn_groupKeys } from '@ember-lattice/core'
import { GroupFilter, groupKeysFilter } from '@ember-lattice/ui'
import type { UiColumn, UiTable } from '@ember-lattice/ui'
import type { FilterNode } from '@ember-lattice/protocol'
import { BLANKS_ID, GroupFilterHarness } from '@ember-lattice/test-support'
import { fn } from '@ember/helper'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import {
  features,
  order,
  orderColumns,
  orderId,
  orderOptions,
  orderRows,
} from 'test-app/ui/fixtures'
import { orderTable, uiColumn } from 'test-app/grid/table-of'
import type { Order, OrderColumnDef } from 'test-app/ui/fixtures'
import ListStyles from 'test-app/list/list-styles'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

module('UI | group filter', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('it shows the filter of the grouped column; a select picks among the grouped columns', async function (assert) {
    const rows = orderRows(10)
    const host = LatticeGrid.stateHost()
    const initial = { grouping: ['customer', 'city'] }
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @initialState={{initial}}
          @stateHost={{host}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <GroupFilter @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const filter = new GroupFilterHarness(ember())
    assert.strictEqual(await filter.count(), 1)
    assert.strictEqual(await filter.sourceColumn(), 'customer')
    await filter.conditionFilter('Customer').enter('b')
    assert.deepEqual(table.getColumn('customer')!.getFilterValue(), {
      column: 'customer',
      op: 'contains',
      value: 'b',
    })
    assert.deepEqual(
      table.getRowModel().rows.map(r => r.getValue('customer')),
      ['Ben'],
      'one group is left',
    )
    await filter.chooseColumn('city')
    assert.strictEqual(await filter.setFilter('City').count(), 1, 'the set filter of City')
    await a11yAuditChecked()
  })

  test('with @sourceColumns and @setFilter, the engine owns the filter', async function (assert) {
    const calls: Array<[string, FilterNode | undefined]> = []
    const values = new Map<string, FilterNode | undefined>()
    const sourceColumns = (table: UiTable): UiColumn[] => [uiColumn(table, 'customer')]
    const setFilter = (id: string, value: FilterNode | undefined) => {
      calls.push([id, value])
      values.set(id, value)
    }
    const getFilter = (id: string) => values.get(id)
    const rows = orderRows(10)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @stateHost={{host}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <GroupFilter
              @table={{grid.table}}
              @sourceColumns={{fn sourceColumns grid.table}}
              @setFilter={{setFilter}}
              @getFilter={{getFilter}}
            />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const filter = new GroupFilterHarness(ember())
    assert.false(await filter.hasColumnChoice(), 'one source column: no select')
    await filter.conditionFilter('Customer').enter('a')
    assert.deepEqual(calls, [['customer', { column: 'customer', op: 'contains', value: 'a' }]])
    assert.strictEqual(table.getColumn('customer')!.getFilterValue(), undefined)
    await a11yAuditChecked()
  })
  test('groupKeysFilter: a source column filter writes group key paths to filterFn_groupKeys', async function (assert) {
    const columns = [
      ...orderColumns(),
      {
        id: 'group',
        header: 'Group',
        accessorFn: () => '',
        filterFn: filterFn_groupKeys,
      },
    ] as Array<OrderColumnDef>
    const table = constructTable({
      features,
      columns,
      data: Array.from({ length: 10 }, (_, i) => order(i)),
      getRowId: (row: Order) => `o${row.id}`,
      initialState: { grouping: ['city', 'customer'] },
    })
    const keys = groupKeysFilter(table, 'group')
    await render(
      <template>
        <ListStyles />
        <GroupFilter @table={{table}} @setFilter={{keys.setFilter}} @getFilter={{keys.getFilter}} />
      </template>,
    )
    const filter = new GroupFilterHarness(ember())
    await filter.chooseColumn('city')
    await filter.setFilter('City').toggle('Lima')
    await filter.setFilter('City').toggle(BLANKS_ID)
    assert.deepEqual(
      table.getColumn('group')!.getFilterValue(),
      [['Oslo'], ['Paris']],
      'the group key paths of the rows that pass, to the deepest filtered level',
    )
    assert.strictEqual(table.getColumn('city')!.getFilterValue(), undefined, 'not a column filter')
    assert.deepEqual(
      table.getRowModel().rows.map(r => r.getValue('city')),
      ['Oslo', 'Paris'],
      'only the chosen groups are left',
    )
    table.setOptions(old => ({ ...old, data: old.data.filter(o => o.city !== 'Paris') }))
    assert.deepEqual(
      table.getColumn('group')!.getFilterValue(),
      [['Oslo']],
      'a data change makes the paths again',
    )
    table.setOptions(old => ({ ...old, data: Array.from({ length: 10 }, (_, i) => order(i)) }))
    assert.deepEqual(
      keys.getFilter('city'),
      { column: 'city', op: 'in', value: ['Oslo', 'Paris'] },
      'the source filter stays in the group keys filter',
    )
    await filter.chooseColumn('customer')
    await filter.conditionFilter('Customer').enter('e')
    assert.deepEqual(table.getColumn('group')!.getFilterValue(), [
      ['Paris', 'Ben'],
      ['Oslo', 'Eve'],
      ['Oslo', 'Dee'],
      ['Paris', 'Eve'],
    ])
    await a11yAuditChecked()
  })
})
