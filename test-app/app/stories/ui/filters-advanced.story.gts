// The advanced filter builder: AND and OR groups, nested 3 deep, that make one filter tree.
// "Apply" writes the tree to the table, and the grid shows the rows that pass. The builder is in
// the toolbar block of the grid. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { AdvancedFilterBuilder } from '@ember-lattice/ui'
import type { FilterNode } from '@ember-lattice/protocol'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, fillIn, query, until } from '../play.ts'
import { uiTable } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds, same, untilShow } from './helpers.ts'
import Surface from '../surface.gts'

const rows = orderRows(40)

const AdvancedFilterDemo: TOC<{
  Args: { label: string; onApply: (node: FilterNode | null) => unknown }
}> = <template>
  <Surface @caption="Build a filter of nested AND and OR groups, then apply it.">
    <div style="display: grid; grid-template-rows: auto 400px">
      <LatticeGrid
        @data={{rows}}
        @getRowId={{orderId}}
        @features={{features}}
        @tableOptions={{orderOptions}}
        @label={{@label}}
        @rowHeight={{32}}
      >
        <:columns as |g|>
          <g.ColumnGroup @id="who" @label="Who" as |who|>
            <who.Column @id="customer" @label="Customer" @filterFn="node" @filter="text" />
            <who.Column @id="city" @label="City" @filterFn="node" @filter="set" />
          </g.ColumnGroup>
          <g.Column
            @id="amount"
            @label="Amount"
            @filterFn="node"
            @filter="number"
            @sortFn="basic"
          />
          <g.Column @id="placed" @label="Placed" @filterFn="node" @filter="date" />
          <g.Column @id="sku" @label="SKU" @filterFn="node" @filter="set" />
        </:columns>
        <:toolbar as |grid|>
          <AdvancedFilterBuilder @table={{uiTable grid.table}} @onApply={{@onApply}} />
        </:toolbar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

/** The 1-based position of a part in its name: `root` is `1`, `1.0` is `1.2.1`. */
const position = (path: string) =>
  path === 'root' ? '1' : ['1', ...path.split('.').map(i => String(Number(i) + 1))].join('.')
const named = (role: string, name: string) => `[role="${role}"][aria-label="${name}"]`
const group = (path: string) => named('group', `Group ${position(path)}`)
const conditionAt = (path: string, part: string) =>
  `${named('group', `Condition ${position(path)}`)} ${part}`
const action = (path: string, name: string) =>
  `${group(path)} > .lt-af-actions [data-action="${name}"]`

export const story = {
  name: 'Lattice/UI/Filters/Advanced builder',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  actions: createStoryActions({
    onApply: (node: FilterNode | null) => `apply ${JSON.stringify(node)}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    const q = (selector: string) => query(element, selector)
    const condition = async (path: string, column: string, op: string, value: string) => {
      await fillIn(q(conditionAt(path, 'select[aria-label="Column"]')), column)
      await fillIn(q(conditionAt(path, 'select[aria-label="Condition"]')), op)
      await fillIn(q(conditionAt(path, 'input[aria-label="Value"]')), value)
    }
    await step('the root group: Customer contains "a", and an OR group', async () => {
      await click(q(action('root', 'add-condition')))
      await condition('0', 'customer', 'contains', 'a')
      await click(q(action('root', 'add-group')))
      await fillIn(q(`${group('1')} select[aria-label="Join"]`), 'or')
    })
    await step('the OR group: Amount < 30, or a group 3 deep with City = Lima', async () => {
      await click(q(action('1', 'add-condition')))
      await condition('1.0', 'amount', 'lt', '30')
      await click(q(action('1', 'add-group')))
      const deep = action('1.1', 'add-group')
      if (!query<HTMLButtonElement>(element, deep).disabled) {
        throw new Error('a group 3 deep can add a group')
      }
      await click(q(action('1.1', 'add-condition')))
      await condition('1.1.0', 'city', 'eq', 'Lima')
    })
    await step('Apply keeps o0, o10 and o30', async () => {
      await click(q('[data-action="apply"]'))
      await untilShow(
        () => same(rowIds(element), ['o0', 'o10', 'o30']),
        () => `the rows (${rowIds(element).join(', ')})`,
      )
    })
    await step('remove the OR group and apply: all of Ada', async () => {
      await click(q(action('1', 'remove')))
      await click(q('[data-action="apply"]'))
      await until(() => rowIds(element).length === 8 && rowIds(element)[1] === 'o5', 'Ada')
    })
  },
}

export const template = <template>
  <AdvancedFilterDemo @label={{story.props.label}} @onApply={{story.actions.onApply}} />
</template>
