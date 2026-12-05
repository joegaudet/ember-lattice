// The harnesses of the filter UIs: each condition kind, the set, multi, floating, group and
// advanced filters.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import type { TOC } from '@ember/component/template-only'
import { ember } from '@harnessed-ts/ember'
import {
  AdvancedFilterBuilder,
  ConditionFilter,
  DateFilter,
  FloatingFilter,
  GroupFilter,
  MultiFilter,
  NumberFilter,
  SetFilter,
  TextFilter,
} from '@ember-lattice/ui'
import {
  AdvancedFilterHarness,
  BLANKS_ID,
  ConditionFilterHarness,
  FloatingFilterHarness,
  GroupFilterHarness,
  MultiFilterHarness,
  SetFilterHarness,
} from '@ember-lattice/test-support'
import ListStyles from 'test-app/list/list-styles'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridColumns } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { featureTable, orderTable, uiColumn } from 'test-app/grid/table-of'

interface Entry {
  serial: bigint
  qty: number
}

/** A small stand-in of the `@ember-lattice/column-types` number type: `1,500` reads as 1500. */
const numberType = {
  name: 'number',
  filterOps: ['gt', 'lt', 'blank'],
  format: (v: unknown) => String(v ?? ''),
  parse: (text: string) => {
    const plain = text.replaceAll(',', '').trim()
    return /^-?\d+$/.test(plain) ? Number(plain) : undefined
  },
}

const ledger: Entry[] = [0, 1, 2].map(i => ({ serial: 2n ** 63n + BigInt(i), qty: i * 1000 }))

/** The ledger columns: Serial (a BigInt filter) and Qty (a column type). */
const LedgerColumns: TOC<{ Args: { g: GridColumns<Entry> } }> = <template>
  <@g.Column @id="serial" @label="Serial" @filterFn="node" @filter="bigint" @sortable={{true}} />
  <@g.Column @id="qty" @label="Qty" @filterFn="node" @type={{numberType}} @sortable={{true}} />
</template>
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from '../ui/page-surface.ts'

module('test-support | filter harnesses', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('ConditionFilterHarness reads and drives the text, number and date kinds', async function (assert) {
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
            <NumberFilter @column={{uiColumn grid.table "amount"}} />
            <DateFilter @column={{uiColumn grid.table "placed"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const amount = table.getColumn('amount')!
    const env = ember()
    const text = ConditionFilterHarness.named(env, 'Customer')
    const number = ConditionFilterHarness.named(env, 'Amount')
    const date = ConditionFilterHarness.named(env, 'Placed')
    assert.strictEqual(await text.op(), 'contains')
    assert.strictEqual((await text.opLabels())[0], 'Contains')
    assert.strictEqual(await text.inputType(), 'text')
    assert.strictEqual(await number.inputType(), 'number')
    assert.strictEqual(await number.inputMode(), 'decimal')
    assert.strictEqual(await date.inputType(), 'date')
    assert.deepEqual((await date.opLabels()).slice(0, 3), ['On', 'Not on', 'Before'])
    await text.enter('Ben')
    assert.strictEqual(await text.value(), 'Ben')
    assert.false(await number.hasRange())
    await number.chooseOp('between')
    assert.strictEqual(await number.op(), 'between')
    assert.true(await number.hasRange())
    await number.enter('10')
    await number.enterTo('40')
    await number.chooseOp('notBlank')
    assert.false(await number.hasValueInput())
    assert.deepEqual(amount.getFilterValue(), { column: 'amount', op: 'notBlank' })
    assert.strictEqual(await ConditionFilterHarness.named(env, 'SKU').count(), 0)
    await a11yAuditChecked()
  })

  test('ConditionFilterHarness reads and drives the BigInt and typed kinds', async function (assert) {
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <LatticeGrid
          @data={{ledger}}
          @features={{features}}
          @stateHost={{host}}
          @label="Ledger"
          @rowHeight={{32}}
        >
          <:columns as |g|><LedgerColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <ConditionFilter @column={{uiColumn grid.table "serial"}} />
            <ConditionFilter @column={{uiColumn grid.table "qty"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = featureTable<Entry>(host)
    const qty = table.getColumn('qty')!
    const env = ember()
    const big = ConditionFilterHarness.named(env, 'Serial')
    assert.strictEqual(await big.inputType(), 'text')
    assert.strictEqual(await big.inputMode(), 'numeric')
    await big.enter('1.5')
    assert.true(await big.isInvalid(), 'a BigInt takes integer text only')
    await big.enter('9223372036854775809')
    assert.false(await big.isInvalid())
    const typed = ConditionFilterHarness.named(env, 'Qty')
    assert.deepEqual(await typed.opLabels(), ['Greater than', 'Less than', 'Blank'])
    assert.strictEqual(await typed.inputType(), 'text', 'locale text')
    await typed.enter('1,500')
    assert.deepEqual(qty.getFilterValue(), { column: 'qty', op: 'gt', value: 1500 })
    await a11yAuditChecked()
  })

  test('SetFilterHarness reads the values and drives the search, the values and Select all', async function (assert) {
    const rows = orderRows(12)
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
            <SetFilter @column={{uiColumn grid.table "city"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const filter = SetFilterHarness.named(ember(), 'City')
    assert.deepEqual(await filter.renderedIds(), [BLANKS_ID, 'Lima', 'Oslo', 'Paris'])
    assert.strictEqual(await filter.allState(), 'true')
    await filter.toggle(BLANKS_ID)
    assert.deepEqual(await filter.selectedIds(), ['Lima', 'Oslo', 'Paris'])
    assert.strictEqual(await filter.allState(), 'mixed')
    await filter.search('o')
    assert.deepEqual(await filter.values(), ['Oslo (3)'])
    await filter.toggleAll()
    assert.strictEqual(await filter.allState(), 'false', 'Select all clears the values shown')
    assert.strictEqual(await filter.list().itemCount(), 1)
    await a11yAuditChecked()
  })

  test('MultiFilterHarness gives the condition part and the set part', async function (assert) {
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
    const city = table.getColumn('city')!
    const filter = MultiFilterHarness.named(ember(), 'City')
    assert.strictEqual(await filter.count(), 1)
    await filter.condition().enter('a')
    await filter.set().toggle('Paris')
    assert.strictEqual(await filter.condition().value(), 'a')
    assert.false((await filter.set().selectedIds()).includes('Paris'))
    assert.deepEqual(city.getFilterValue(), {
      op: 'and',
      nodes: [
        { column: 'city', op: 'contains', value: 'a' },
        {
          op: 'or',
          nodes: [
            { column: 'city', op: 'in', value: ['Lima', 'Oslo'] },
            { column: 'city', op: 'blank' },
          ],
        },
      ],
    })
    await a11yAuditChecked()
  })

  test('FloatingFilterHarness types a filter and reads the current filter', async function (assert) {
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
    const amount = table.getColumn('amount')!
    const filter = FloatingFilterHarness.named(ember(), 'Amount')
    assert.true(await filter.isTabStop(), 'out of a grid, the input is a tab stop')
    await filter.enter('< 30')
    assert.strictEqual(await filter.value(), '< 30')
    assert.deepEqual(amount.getFilterValue(), { column: 'amount', op: 'lt', value: 30 })
    await a11yAuditChecked()
  })

  test('GroupFilterHarness picks the source column and gives its filter', async function (assert) {
    const rows = orderRows(10)
    const host = LatticeGrid.stateHost()
    const initial = { grouping: ['city', 'customer'] }
    await render(
      <template>
        <ListStyles />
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
    assert.true(await filter.hasColumnChoice())
    assert.strictEqual(await filter.sourceColumn(), 'city')
    assert.strictEqual(await filter.setFilter('City').count(), 1)
    await filter.chooseColumn('customer')
    assert.strictEqual(await filter.sourceColumn(), 'customer')
    await filter.conditionFilter('Customer').enter('Eve')
    assert.deepEqual(table.getColumn('customer')!.getFilterValue(), {
      column: 'customer',
      op: 'contains',
      value: 'Eve',
    })
    await a11yAuditChecked()
  })

  test('AdvancedFilterHarness finds the groups and conditions by path', async function (assert) {
    const rows = orderRows(20)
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
            <AdvancedFilterBuilder @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const builder = new AdvancedFilterHarness(ember())
    const root = await builder.group('root')
    assert.true(await root.canAddGroup())
    await root.addGroup()
    const group = await builder.group('0')
    await group.addCondition()
    await group.addCondition()
    const second = await builder.condition('0.1')
    await second.setColumn('amount')
    await second.setOp('between')
    await second.enter('10')
    await second.enterTo('40')
    await (await builder.condition('0.0')).remove()
    await builder.apply()
    assert.deepEqual(
      table.getRowModel().rows.map(r => r.id),
      ['o1', 'o2', 'o3', 'o4'],
    )
    await group.remove()
    await builder.clear()
    assert.strictEqual(table.getRowModel().rows.length, 20)
    await a11yAuditChecked()
  })
})
