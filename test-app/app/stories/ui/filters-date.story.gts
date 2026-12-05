// The date filter of a column: a date input that writes an ISO date. The filter is in the
// toolbar block, and the grid below shows the rows that pass. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { DateFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { uiColumn } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

const rows = orderRows(28)

const DateFilterDemo: TOC<{ Args: { label: string } }> = <template>
  <Surface @caption="Filter the Placed column by date. The grid shows the rows that pass.">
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
          <DateFilter @column={{uiColumn grid.table "placed"}} />
        </:toolbar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

export const story = {
  name: 'Lattice/UI/Filters/Date',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const value = query<HTMLInputElement>(element, 'input[aria-label="Filter value"]')
    await step('the value input is a date input', () => {
      if (value.type !== 'date') throw new Error(`the input type is ${value.type}`)
    })
    await step('On or after 2024-01-26 keeps the last three days', async () => {
      await fillIn(query(element, 'select[aria-label="Condition"]'), 'gte')
      await fillIn(value, '2024-01-26')
      await until(() => same(rowIds(element), ['o25', 'o26', 'o27']), 'the rows o25 to o27')
    })
  },
}

export const template = <template><DateFilterDemo @label={{story.props.label}} /></template>
