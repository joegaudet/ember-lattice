// The advanced filter builder: AND and OR groups, nested 3 deep, that make a protocol FilterNode.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, fillIn, render, select } from '@ember/test-helpers'
import { FILTER_OPS, parseRowsRequest } from '@ember-lattice/protocol'
import type { FilterNode } from '@ember-lattice/protocol'
import { AdvancedFilterBuilder, advancedFilter } from '@ember-lattice/ui'
import { makeOrders } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

const at = (path: string, part: string) => `[data-path="${path}"] > ${part}`

module('UI | advanced filter builder', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('it builds nested AND and OR groups into a FilterNode and applies it', async function (assert) {
    const table = makeOrders(40)
    let applied: FilterNode | null | undefined
    const onApply = (node: FilterNode | null) => (applied = node)
    await render(
      <template><AdvancedFilterBuilder @table={{table}} @onApply={{onApply}} /></template>,
    )
    assert.dom('[data-path="root"]').hasAttribute('role', 'group')

    // Root (AND): customer contains "a", and a group (OR).
    await click(at('root', '.lt-af-actions [data-action="add-condition"]'))
    await select(at('0', 'select[aria-label="Column"]'), 'customer')
    await select(at('0', 'select[aria-label="Condition"]'), 'contains')
    await fillIn(at('0', 'input[aria-label="Value"]'), 'a')
    await click(at('root', '.lt-af-actions [data-action="add-group"]'))
    await select(at('1', 'select[aria-label="Join"]'), 'or')

    // The OR group: amount < 30, or a group (AND, depth 3) with one condition.
    await click(at('1', '.lt-af-actions [data-action="add-condition"]'))
    await select(at('1.0', 'select[aria-label="Column"]'), 'amount')
    await select(at('1.0', 'select[aria-label="Condition"]'), 'lt')
    await fillIn(at('1.0', 'input[aria-label="Value"]'), '30')
    await click(at('1', '.lt-af-actions [data-action="add-group"]'))
    assert
      .dom(at('1.1', '.lt-af-actions [data-action="add-group"]'))
      .isDisabled('a group 3 deep cannot have a group')
    await click(at('1.1', '.lt-af-actions [data-action="add-condition"]'))
    await select(at('1.1.0', 'select[aria-label="Column"]'), 'city')
    await select(at('1.1.0', 'select[aria-label="Condition"]'), 'eq')
    await fillIn(at('1.1.0', 'input[aria-label="Value"]'), 'Lima')

    await click('[data-action="apply"]')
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

    await click(at('1', '.lt-af-actions [data-action="remove"]'))
    await click('[data-action="apply"]')
    assert.deepEqual(applied, {
      op: 'and',
      nodes: [{ column: 'customer', op: 'contains', value: 'a' }],
    })
    await click('[data-action="clear"]')
    assert.strictEqual(applied, null)
    assert.strictEqual(table.getRowModel().rows.length, 40)
    await a11yAuditChecked()
  })
})
