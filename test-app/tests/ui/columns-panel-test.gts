// The columns tool panel: an APG tree of the column groups, with visibility, reorder by drag
// and by keyboard, and a row group drop zone.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { tracked } from '@glimmer/tracking'
import { fromAgGrid } from '@ember-lattice/protocol'
import { ColumnsPanel, EMPTY_PIVOT } from '@ember-lattice/ui'
import type { PivotState } from '@ember-lattice/ui'
import { ColumnsPanelHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, makePivotOrders, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import type { OrderTable } from 'test-app/ui/fixtures'
import { orderTable } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

const panel = () => new ColumnsPanelHarness(ember())
const leafOrder = (table: OrderTable) => table.getAllLeafColumns().map(c => c.id)

module('UI | columns panel', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('a tree of the columns: checking an item sets the visibility', async function (assert) {
    const rows = orderRows(5)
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
            <ColumnsPanel @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const tree = panel()
    assert.strictEqual(await tree.label(), 'Columns')
    assert.deepEqual(await tree.itemIds(), ['who', 'customer', 'city', 'amount', 'placed', 'sku'])
    assert.true(await tree.item('Who').expanded())
    assert.strictEqual(await tree.item('Customer').level(), 2)
    assert.strictEqual(await tree.tabStops(), 1, 'one tab stop')
    await tree.item('City').toggle()
    assert.false(table.getColumn('city')!.getIsVisible())
    assert.strictEqual(await tree.item('City').checked(), 'false')
    assert.strictEqual(await tree.item('Who').checked(), 'mixed')
    await tree.item('Who').toggle()
    assert.true(table.getColumn('city')!.getIsVisible(), 'a group checks all its columns')
    await a11yAuditChecked()
  })

  test('the keyboard moves, toggles, collapses and reorders', async function (assert) {
    const rows = orderRows(5)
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
            <ColumnsPanel @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const tree = panel()
    await tree.item('Who').focus()
    await tree.item('Who').press('ArrowDown')
    assert.true(await tree.item('Customer').isFocused())
    await tree.item('Customer').press(' ')
    assert.false(table.getColumn('customer')!.getIsVisible(), 'Space toggles')
    await tree.item('Customer').press('ArrowDown', { altKey: true })
    assert.deepEqual(leafOrder(table), ['city', 'customer', 'amount', 'placed', 'sku'])
    assert.true(await tree.item('Customer').isFocused(), 'the moved item keeps the focus')
    await tree.item('Customer').press('ArrowLeft')
    assert.true(await tree.item('Who').isFocused(), 'Left goes to the parent')
    await tree.item('Who').press('ArrowLeft')
    assert.false(await tree.item('Who').expanded())
    assert.strictEqual(await tree.item('City').count(), 0)
    await a11yAuditChecked()
  })

  test('drag to reorder, and drag to the row group zone', async function (assert) {
    const rows = orderRows(5)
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
            <ColumnsPanel @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const tree = panel()
    await tree.item('SKU').dragTo(tree.item('Amount'))
    assert.deepEqual(leafOrder(table), ['customer', 'city', 'sku', 'amount', 'placed'])
    await tree.item('City').dragToZone('Row groups')
    assert.deepEqual(table.atoms.grouping.get(), ['city'])
    assert.deepEqual(await tree.zone('Row groups').columns(), ['City'])
    await tree.zone('Row groups').chip('City').remove()
    assert.deepEqual(table.atoms.grouping.get(), [])
    await a11yAuditChecked()
  })

  test('the Values and Pivot zones: drag and keyboard give the state of the wire request', async function (assert) {
    class Holder {
      @tracked state: PivotState = EMPTY_PIVOT
    }
    const holder = new Holder()
    const onChange = (next: PivotState) => (holder.state = next)
    const rows = orderRows(5)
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
            <ColumnsPanel
              @table={{grid.table}}
              @pivot={{holder.state}}
              @onPivotChange={{onChange}}
            />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const tree = panel()
    assert.true(await tree.hasZone('Values'))
    assert.true(await tree.hasZone('Column labels'))
    await tree.item('City').dragToZone('Row groups')
    await tree.item('Amount').dragToZone('Values')
    assert.deepEqual(holder.state.rowGroupCols, [{ id: 'city', displayName: 'City' }])
    assert.deepEqual(holder.state.valueCols, [
      { id: 'amount', displayName: 'Amount', aggFunc: 'sum' },
    ])
    assert.deepEqual(table.atoms.grouping.get(), [], 'a controlled panel does not write the table')
    await tree.zone('Values').chip('Amount').setAggregate('avg')
    assert.strictEqual(holder.state.valueCols[0]?.aggFunc, 'avg')
    assert.strictEqual(await tree.zone('Values').chip('Amount').aggregate(), 'avg')
    await tree.item('Placed').press('P', { altKey: true })
    assert.deepEqual(holder.state.pivotCols, [{ id: 'placed', displayName: 'Placed' }])
    await tree.item('SKU').press('G', { altKey: true })
    assert.deepEqual(
      holder.state.rowGroupCols.map(c => c.id),
      ['city', 'sku'],
      'Alt+G adds to the row groups',
    )
    await tree.item('Customer').press('V', { altKey: true })
    assert.strictEqual(holder.state.valueCols.length, 2, 'Alt+V adds to the values')
    await tree.zone('Values').chip('Customer').remove()
    await tree.togglePivotMode()
    assert.true(holder.state.pivotMode)
    assert.true(await tree.pivotMode())
    const request = fromAgGrid({
      startRow: 0,
      endRow: 50,
      ...holder.state,
      groupKeys: [],
      filterModel: null,
      sortModel: [],
    })
    assert.deepEqual(request.group.by, ['city', 'sku'])
    assert.deepEqual(request.pivot, {
      by: ['placed'],
      values: [{ column: 'amount', fn: 'avg', as: 'amount' }],
    })
    await a11yAuditChecked()
  })

  test('with no @pivot, the zones write the client engine: grouping and columnPivoting', async function (assert) {
    // The engine form: a test of the client pivot of the engine (columnPivotingFeature).
    const table = makePivotOrders(5)
    await render(<template><ColumnsPanel @table={{table}} /></template>)
    const tree = panel()
    await tree.item('City').dragToZone('Row groups')
    await tree.item('Amount').dragToZone('Values')
    await tree.item('Customer').dragToZone('Column labels')
    await tree.togglePivotMode()
    assert.deepEqual(table.atoms.grouping.get(), ['city'])
    assert.deepEqual(table.atoms.columnPivoting.get(), {
      enabled: true,
      by: ['customer'],
      values: [{ column: 'amount', fn: 'sum' }],
    })
    assert.deepEqual(await tree.zone('Values').columns(), ['Amount'])
    assert.deepEqual(await tree.zone('Column labels').columns(), ['Customer'])
    assert.ok(table.getPivotResult(), 'the engine pivots')
    await a11yAuditChecked()
  })
  test('"Show values as" on a Values chip writes the engine showAs', async function (assert) {
    // The engine form: a test of the client pivot of the engine (columnPivotingFeature).
    const table = makePivotOrders(5)
    await render(<template><ColumnsPanel @table={{table}} /></template>)
    const tree = panel()
    await tree.item('Amount').press('V', { altKey: true })
    const amount = tree.zone('Values').chip('Amount')
    assert.deepEqual(await amount.showAsLabels(), [
      'No calculation',
      '% of grand total',
      '% of row total',
      '% of column total',
    ])
    await amount.setShowAs('percentOfRowTotal')
    assert.deepEqual(table.atoms.columnPivoting.get().values, [
      { column: 'amount', fn: 'sum', showAs: 'percentOfRowTotal' },
    ])
    await amount.setAggregate('max')
    assert.deepEqual(
      table.atoms.columnPivoting.get().values,
      [{ column: 'amount', fn: 'max', showAs: 'percentOfRowTotal' }],
      'a new aggregate keeps the mode',
    )
    await amount.setShowAs('')
    assert.strictEqual(await amount.showAs(), '')
    assert.deepEqual(table.atoms.columnPivoting.get().values, [{ column: 'amount', fn: 'max' }])
    await a11yAuditChecked()
  })

  test('Alt+ArrowUp and Alt+ArrowDown on a zone chip move it in the zone', async function (assert) {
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
            <ColumnsPanel @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const tree = panel()
    await tree.item('City').press('G', { altKey: true })
    await tree.item('Customer').press('G', { altKey: true })
    assert.strictEqual(table.getRowModel().rows[0]!.groupingColumnId, 'city')
    const city = tree.zone('Row groups').chip('City')
    assert.true(await city.isTabStop())
    assert.strictEqual(await city.keyShortcuts(), 'Alt+ArrowUp Alt+ArrowDown')
    await city.move('down')
    assert.deepEqual(table.atoms.grouping.get(), ['customer', 'city'])
    assert.strictEqual(
      table.getRowModel().rows[0]!.groupingColumnId,
      'customer',
      'the row group order changes the rows',
    )
    assert.true(await city.isFocused(), 'the moved chip keeps the focus')
    await city.move('down')
    assert.deepEqual(table.atoms.grouping.get(), ['customer', 'city'], 'the last chip stays')
    await city.move('up')
    assert.deepEqual(table.atoms.grouping.get(), ['city', 'customer'])
    await a11yAuditChecked()
  })
})
