// The UI filter functions: column filters, the quick filter and the advanced filter, and their
// parity with the protocol evaluator.
// The engine form: these tests render nothing, and call the filter functions on the engine table.
import { module, test } from 'qunit'
import { FILTER_OPS, evaluate, parseRowsRequest } from '@ember-lattice/protocol'
import type { AllowList, FilterNode, RowsRequest } from '@ember-lattice/protocol'
import { setAdvancedFilter, setQuickFilter } from '@ember-lattice/ui'
import { makeOrders, order } from 'test-app/ui/fixtures'

const allowList: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true, filter: FILTER_OPS },
  { name: 'customer', type: 'string', filter: FILTER_OPS, search: true },
  { name: 'city', type: 'string', filter: FILTER_OPS, search: true },
  { name: 'amount', type: 'number', filter: FILTER_OPS },
  { name: 'placed', type: 'date', filter: FILTER_OPS },
  { name: 'sku', type: 'string', filter: FILTER_OPS },
]

const request = (filter: FilterNode): RowsRequest => ({
  v: 1,
  range: { start: 0, end: 1000 },
  sort: [{ column: 'id', dir: 'asc' }],
  filter,
  group: { by: [], keys: [] },
  aggregate: [],
})

const trees: FilterNode[] = [
  { column: 'customer', op: 'contains', value: 'e' },
  { column: 'amount', op: 'between', value: [50, 200] },
  { column: 'city', op: 'blank' },
  { op: 'not', node: { column: 'amount', op: 'gt', value: 100 } },
  {
    op: 'or',
    nodes: [
      { column: 'city', op: 'in', value: ['Oslo', 'Lima'] },
      {
        op: 'and',
        nodes: [
          { column: 'placed', op: 'gte', value: '2024-01-10' },
          { column: 'sku', op: 'endsWith', value: '3' },
        ],
      },
    ],
  },
]

module('UI | filter functions', function () {
  test('the node filterFn keeps the same rows as the protocol evaluator', function (assert) {
    const rows = Array.from({ length: 60 }, (_, i): Record<string, unknown> => ({ ...order(i) }))
    for (const tree of trees) {
      assert.true(parseRowsRequest(request(tree), allowList).ok, 'the tree is a valid FilterNode')
      const expected = evaluate(request(tree), rows, allowList).rows.map(r => `o${String(r.id)}`)
      const table = makeOrders(60)
      setAdvancedFilter(table, tree)
      const actual = table.getRowModel().rows.map(r => r.id)
      assert.deepEqual(actual, expected, JSON.stringify(tree))
    }
  })

  test('a column filter value is a FilterNode, and the node filterFn applies it', function (assert) {
    const table = makeOrders(28)
    table.getColumn('amount')!.setFilterValue({ column: 'amount', op: 'lt', value: 30 })
    assert.deepEqual(
      table.getRowModel().rows.map(r => r.id),
      ['o0', 'o1', 'o2'],
    )
  })

  test('a set filter with no value selected keeps no row, and is not removed', function (assert) {
    const table = makeOrders(10)
    table.getColumn('city')!.setFilterValue({ column: 'city', op: 'in', value: [] })
    assert.strictEqual(table.getRowModel().rows.length, 0)
    assert.strictEqual(table.atoms.columnFilters.get().length, 1)
  })

  test('the quick filter and the advanced filter share the global filter', function (assert) {
    const table = makeOrders(40)
    setQuickFilter(table, 'ada')
    assert.strictEqual(table.getRowModel().rows.length, 8, 'Ada is every fifth row')
    setAdvancedFilter(table, { column: 'amount', op: 'lt', value: 200 })
    assert.deepEqual(
      table.getRowModel().rows.map(r => r.id),
      ['o0', 'o5', 'o10', 'o15'],
      'both apply',
    )
    setQuickFilter(table, '')
    assert.strictEqual(table.getRowModel().rows.length, 18, 'the advanced filter stays')
    setAdvancedFilter(table, null)
    assert.strictEqual(table.getRowModel().rows.length, 40)
    assert.strictEqual(table.atoms.globalFilter.get(), undefined, 'an empty value is removed')
  })
})
