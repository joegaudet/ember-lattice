// The column filter UIs: text, number, date, set, multi and the floating filter.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, settled } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import {
  DateFilter,
  FloatingFilter,
  MultiFilter,
  NumberFilter,
  SetFilter,
  TextFilter,
} from '@ember-lattice/ui'
import {
  BLANKS_ID,
  ConditionFilterHarness,
  FloatingFilterHarness,
  MultiFilterHarness,
  SetFilterHarness,
} from '@ember-lattice/test-support'
import ListStyles from 'test-app/list/list-styles'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import type { OrderTable } from 'test-app/ui/fixtures'
import { orderTable, uiColumn } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

const ids = (table: OrderTable) => table.getRowModel().rows.map(r => r.id)

module('UI | filters', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the text filter writes a contains node, and a not-contains node', async function (assert) {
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
            <TextFilter @column={{uiColumn grid.table "customer"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const column = table.getColumn('customer')!
    const filter = ConditionFilterHarness.named(ember(), 'Customer')
    assert.strictEqual(await filter.count(), 1, 'the group "Filter Customer"')
    await filter.enter('b')
    assert.deepEqual(column.getFilterValue(), { column: 'customer', op: 'contains', value: 'b' })
    assert.deepEqual(ids(table), ['o1', 'o6'])
    await filter.chooseOp('notContains')
    assert.deepEqual(column.getFilterValue(), {
      op: 'not',
      node: { column: 'customer', op: 'contains', value: 'b' },
    })
    assert.strictEqual(table.getRowModel().rows.length, 8)
    await filter.enter('')
    assert.strictEqual(column.getFilterValue(), undefined, 'an empty value removes the filter')
    await a11yAuditChecked()
  })

  test('the number filter parses numbers and has a between range', async function (assert) {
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
            <NumberFilter @column={{uiColumn grid.table "amount"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const column = table.getColumn('amount')!
    const filter = ConditionFilterHarness.named(ember(), 'Amount')
    await filter.chooseOp('between')
    assert.true(await filter.hasRange())
    await filter.enter('20')
    await filter.enterTo('40')
    assert.deepEqual(column.getFilterValue(), { column: 'amount', op: 'between', value: [20, 40] })
    assert.deepEqual(ids(table), ['o2', 'o3', 'o4'])
    await filter.chooseOp('blank')
    assert.false(await filter.hasValueInput(), 'blank has no value')
    assert.deepEqual(ids(table), ['o6'])
    await a11yAuditChecked()
  })

  test('the date filter writes ISO dates', async function (assert) {
    const rows = orderRows(28)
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
            <DateFilter @column={{uiColumn grid.table "placed"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const column = table.getColumn('placed')!
    const filter = ConditionFilterHarness.named(ember(), 'Placed')
    assert.strictEqual(await filter.inputType(), 'date')
    await filter.chooseOp('gte')
    await filter.enter('2024-01-26')
    assert.deepEqual(column.getFilterValue(), { column: 'placed', op: 'gte', value: '2024-01-26' })
    assert.deepEqual(ids(table), ['o25', 'o26', 'o27'])
    await a11yAuditChecked()
  })

  test('the set filter lists the faceted values with counts, and toggles them', async function (assert) {
    const rows = orderRows(12)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <ListStyles />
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
            <SetFilter @column={{uiColumn grid.table "city"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const column = table.getColumn('city')!
    const filter = SetFilterHarness.named(ember(), 'City')
    assert.deepEqual(await filter.values(), ['(Blanks) (3)', 'Lima (3)', 'Oslo (3)', 'Paris (3)'])
    assert.deepEqual(
      await filter.selectedIds(),
      [BLANKS_ID, 'Lima', 'Oslo', 'Paris'],
      'all are selected',
    )
    await filter.toggle('Paris')
    assert.deepEqual(column.getFilterValue(), {
      op: 'or',
      nodes: [
        { column: 'city', op: 'in', value: ['Lima', 'Oslo'] },
        { column: 'city', op: 'blank' },
      ],
    })
    assert.strictEqual(table.getRowModel().rows.length, 9)
    assert.strictEqual(await filter.allState(), 'mixed')
    await filter.toggleAll()
    assert.strictEqual(column.getFilterValue(), undefined, 'all selected removes the filter')
    await filter.toggleAll()
    assert.deepEqual(column.getFilterValue(), { column: 'city', op: 'in', value: [] })
    assert.strictEqual(table.getRowModel().rows.length, 0)
    await filter.search('li')
    assert.deepEqual(await filter.values(), ['Lima (3)'])
    await a11yAuditChecked()
  })

  test('the set filter virtualizes a long list', async function (assert) {
    const rows = orderRows(500)
    await render(
      <template>
        <ListStyles />
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <SetFilter @column={{uiColumn grid.table "sku"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const rendered = (await SetFilterHarness.named(ember(), 'SKU').renderedIds()).length
    assert.true(rendered > 0 && rendered < 100, `only the rows in view render (${rendered})`)
    await a11yAuditChecked()
  })

  test('the multi filter combines a text filter and a set filter', async function (assert) {
    const rows = orderRows(12)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <ListStyles />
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
            <MultiFilter @column={{uiColumn grid.table "city"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const column = table.getColumn('city')!
    const filter = MultiFilterHarness.named(ember(), 'City')
    await filter.condition().enter('o')
    assert.deepEqual(column.getFilterValue(), { column: 'city', op: 'contains', value: 'o' })
    await filter.set().toggle('Oslo')
    assert.deepEqual(column.getFilterValue(), {
      op: 'and',
      nodes: [
        { column: 'city', op: 'contains', value: 'o' },
        {
          op: 'or',
          nodes: [
            { column: 'city', op: 'in', value: ['Lima', 'Paris'] },
            { column: 'city', op: 'blank' },
          ],
        },
      ],
    })
    assert.deepEqual(ids(table), [], 'no city has an o and is not Oslo')
    await a11yAuditChecked()
  })

  test('the floating filter edits a simple condition, and shows the current filter', async function (assert) {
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
            <FloatingFilter @column={{uiColumn grid.table "amount"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const column = table.getColumn('amount')!
    const filter = FloatingFilterHarness.named(ember(), 'Amount')
    await filter.enter('>= 70')
    assert.deepEqual(column.getFilterValue(), { column: 'amount', op: 'gte', value: 70 })
    assert.deepEqual(ids(table), ['o7', 'o8', 'o9'])
    column.setFilterValue({ column: 'amount', op: 'eq', value: 30 })
    await settled()
    assert.strictEqual(await filter.value(), '= 30')
    await a11yAuditChecked()
  })
})
