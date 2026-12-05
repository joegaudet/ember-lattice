// The number filter of a column: a "Between" range and a "Blank" condition. The filter is in the
// toolbar block, and the grid below shows the rows that pass. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { NumberFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { uiColumn } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

const rows = orderRows(10)

const NumberFilterDemo: TOC<{ Args: { label: string } }> = <template>
  <Surface @caption="Filter the Amount column. The grid shows the rows that pass.">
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
          <NumberFilter @column={{uiColumn grid.table "amount"}} />
        </:toolbar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

export const story = {
  name: 'Lattice/UI/Filters/Number',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const condition = query(element, 'select[aria-label="Condition"]')
    await step('Between 20 and 40 keeps three rows', async () => {
      await fillIn(condition, 'between')
      await fillIn(query(element, 'input[aria-label="Filter value"]'), '20')
      await fillIn(query(element, 'input[aria-label="Filter value to"]'), '40')
      await until(() => same(rowIds(element), ['o2', 'o3', 'o4']), 'the rows o2 to o4')
    })
    await step('Blank has no value input, and keeps the row with no amount', async () => {
      await fillIn(condition, 'blank')
      await until(() => same(rowIds(element), ['o6']), 'the row o6')
      if (element.querySelector('input[aria-label="Filter value"]')) {
        throw new Error('Blank shows a value input')
      }
    })
  },
}

export const template = <template><NumberFilterDemo @label={{story.props.label}} /></template>
