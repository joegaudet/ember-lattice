// The column filter UIs: text, number, date, set, multi and the floating filter.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, fillIn, findAll, render, select, settled } from '@ember/test-helpers'
import {
  DateFilter,
  FloatingFilter,
  MultiFilter,
  NumberFilter,
  SetFilter,
  TextFilter,
} from '@ember-lattice/ui'
import ListStyles from 'test-app/list/list-styles'
import { makeOrders } from 'test-app/ui/fixtures'
import UiStyles from 'test-app/ui/ui-styles'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const ids = (table: ReturnType<typeof makeOrders>) => table.getRowModel().rows.map(r => r.id)

module('UI | filters', function (hooks) {
  setupRenderingTest(hooks)

  test('the text filter writes a contains node, and a not-contains node', async function (assert) {
    const table = makeOrders(10)
    const column = table.getColumn('customer')!
    await render(<template><UiStyles /><TextFilter @column={{column}} /></template>)
    assert.dom('[role="group"]').hasAria('label', 'Filter Customer')
    await fillIn('input[aria-label="Filter value"]', 'b')
    assert.deepEqual(column.getFilterValue(), { column: 'customer', op: 'contains', value: 'b' })
    assert.deepEqual(ids(table), ['o1', 'o6'])
    await select('select[aria-label="Condition"]', 'notContains')
    assert.deepEqual(column.getFilterValue(), {
      op: 'not',
      node: { column: 'customer', op: 'contains', value: 'b' },
    })
    assert.strictEqual(table.getRowModel().rows.length, 8)
    await fillIn('input[aria-label="Filter value"]', '')
    assert.strictEqual(column.getFilterValue(), undefined, 'an empty value removes the filter')
    await a11yAuditChecked()
  })

  test('the number filter parses numbers and has a between range', async function (assert) {
    const table = makeOrders(10)
    const column = table.getColumn('amount')!
    await render(<template><UiStyles /><NumberFilter @column={{column}} /></template>)
    await select('select[aria-label="Condition"]', 'between')
    await fillIn('input[aria-label="Filter value"]', '20')
    await fillIn('input[aria-label="Filter value to"]', '40')
    assert.deepEqual(column.getFilterValue(), { column: 'amount', op: 'between', value: [20, 40] })
    assert.deepEqual(ids(table), ['o2', 'o3', 'o4'])
    await select('select[aria-label="Condition"]', 'blank')
    assert.dom('input[aria-label="Filter value"]').doesNotExist('blank has no value')
    assert.deepEqual(ids(table), ['o6'])
    await a11yAuditChecked()
  })

  test('the date filter writes ISO dates', async function (assert) {
    const table = makeOrders(28)
    const column = table.getColumn('placed')!
    await render(<template><UiStyles /><DateFilter @column={{column}} /></template>)
    assert.dom('input[aria-label="Filter value"]').hasAttribute('type', 'date')
    await select('select[aria-label="Condition"]', 'gte')
    await fillIn('input[aria-label="Filter value"]', '2024-01-26')
    assert.deepEqual(column.getFilterValue(), { column: 'placed', op: 'gte', value: '2024-01-26' })
    assert.deepEqual(ids(table), ['o25', 'o26', 'o27'])
    await a11yAuditChecked()
  })

  test('the set filter lists the faceted values with counts, and toggles them', async function (assert) {
    const table = makeOrders(12)
    const column = table.getColumn('city')!
    await render(
      <template>
        <UiStyles />
        <ListStyles />
        <SetFilter @column={{column}} />
      </template>,
    )
    const options = () =>
      findAll('[role="option"]').map(o => o.textContent!.replace(/\s+/g, ' ').trim())
    assert.deepEqual(options(), ['(Blanks) (3)', 'Lima (3)', 'Oslo (3)', 'Paris (3)'])
    assert.dom('[role="option"][aria-selected="true"]').exists({ count: 4 }, 'all are selected')
    await click('[role="option"][data-item-id="Paris"]')
    assert.deepEqual(column.getFilterValue(), {
      op: 'or',
      nodes: [
        { column: 'city', op: 'in', value: ['Lima', 'Oslo'] },
        { column: 'city', op: 'blank' },
      ],
    })
    assert.strictEqual(table.getRowModel().rows.length, 9)
    await click('[role="checkbox"][aria-label="Select all"]')
    assert.strictEqual(column.getFilterValue(), undefined, 'all selected removes the filter')
    await click('[role="checkbox"][aria-label="Select all"]')
    assert.deepEqual(column.getFilterValue(), { column: 'city', op: 'in', value: [] })
    assert.strictEqual(table.getRowModel().rows.length, 0)
    await fillIn('input[aria-label="Search values"]', 'li')
    assert.deepEqual(options(), ['Lima (3)'])
    await a11yAuditChecked()
  })

  test('the set filter virtualizes a long list', async function (assert) {
    const table = makeOrders(500)
    const column = table.getColumn('sku')!
    await render(
      <template>
        <UiStyles />
        <ListStyles />
        <SetFilter @column={{column}} />
      </template>,
    )
    const rendered = findAll('[role="option"]').length
    assert.true(rendered > 0 && rendered < 100, `only the rows in view render (${rendered})`)
    await a11yAuditChecked()
  })

  test('the multi filter combines a text filter and a set filter', async function (assert) {
    const table = makeOrders(12)
    const column = table.getColumn('city')!
    await render(
      <template>
        <UiStyles />
        <ListStyles />
        <MultiFilter @column={{column}} />
      </template>,
    )
    await fillIn('input[aria-label="Filter value"]', 'o')
    assert.deepEqual(column.getFilterValue(), { column: 'city', op: 'contains', value: 'o' })
    await click('[role="option"][data-item-id="Oslo"]')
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
    const table = makeOrders(10)
    const column = table.getColumn('amount')!
    await render(<template><UiStyles /><FloatingFilter @column={{column}} /></template>)
    await fillIn('input', '>= 70')
    assert.deepEqual(column.getFilterValue(), { column: 'amount', op: 'gte', value: 70 })
    assert.deepEqual(ids(table), ['o7', 'o8', 'o9'])
    column.setFilterValue({ column: 'amount', op: 'eq', value: 30 })
    await settled()
    assert.dom('input').hasValue('= 30')
    await a11yAuditChecked()
  })
})
