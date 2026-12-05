// The advanced filter builder: AND and OR groups, nested 3 deep, that make a protocol FilterNode.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { FILTER_OPS, parseRowsRequest } from '@ember-lattice/protocol'
import type { FilterNode } from '@ember-lattice/protocol'
import { AdvancedFilterBuilder, advancedFilter } from '@ember-lattice/ui'
import { AdvancedFilterHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { orderTable } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

module('UI | advanced filter builder', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('it builds nested AND and OR groups into a FilterNode and applies it', async function (assert) {
    const rows = orderRows(40)
    const host = LatticeGrid.stateHost()
    let applied: FilterNode | null | undefined
    const onApply = (node: FilterNode | null) => (applied = node)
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
            <AdvancedFilterBuilder @table={{grid.table}} @onApply={{onApply}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const builder = new AdvancedFilterHarness(ember())
    const root = await builder.group('root')
    assert.strictEqual(await root.count(), 1, 'the root is a group')

    // Root (AND): customer contains "a", and a group (OR).
    await root.addCondition()
    const first = await builder.condition('0')
    await first.setColumn('customer')
    await first.setOp('contains')
    await first.enter('a')
    await root.addGroup()
    const or = await builder.group('1')
    await or.setJoin('or')

    // The OR group: amount < 30, or a group (AND, depth 3) with one condition.
    await or.addCondition()
    const amount = await builder.condition('1.0')
    await amount.setColumn('amount')
    await amount.setOp('lt')
    await amount.enter('30')
    await or.addGroup()
    const deep = await builder.group('1.1')
    assert.false(await deep.canAddGroup(), 'a group 3 deep cannot have a group')
    await deep.addCondition()
    const city = await builder.condition('1.1.0')
    await city.setColumn('city')
    await city.setOp('eq')
    await city.enter('Lima')

    await builder.apply()
    const expected: FilterNode = {
      op: 'and',
      nodes: [
        { column: 'customer', op: 'contains', value: 'a' },
        {
          op: 'or',
          nodes: [
            { column: 'amount', op: 'lt', value: 30 },
            { op: 'and', nodes: [{ column: 'city', op: 'eq', value: 'Lima' }] },
          ],
        },
      ],
    }
    assert.deepEqual(applied, expected)
    assert.deepEqual(advancedFilter(table), expected, 'the table has the tree')
    const allow = ['customer', 'city', 'amount', 'placed', 'sku'].map(name => ({
      name,
      type: name === 'amount' ? ('number' as const) : ('string' as const),
      filter: FILTER_OPS,
    }))
    const parsed = parseRowsRequest(
      {
        v: 1,
        range: { start: 0, end: 10 },
        sort: [],
        filter: applied!,
        group: { by: [], keys: [] },
        aggregate: [],
      },
      allow,
    )
    assert.true(parsed.ok, 'the protocol accepts the tree')
    // Only Ada has an "a" (i % 5 = 0). Of those, amount < 30 is o0, and Lima (i % 4 = 2) is o10, o30.
    assert.deepEqual(
      table.getRowModel().rows.map(r => r.id),
      ['o0', 'o10', 'o30'],
    )

    await (await builder.group('1')).remove()
    await builder.apply()
    assert.deepEqual(applied, {
      op: 'and',
      nodes: [{ column: 'customer', op: 'contains', value: 'a' }],
    })
    await builder.clear()
    assert.strictEqual(applied, null)
    assert.strictEqual(table.getRowModel().rows.length, 40)
    await a11yAuditChecked()
  })
})
