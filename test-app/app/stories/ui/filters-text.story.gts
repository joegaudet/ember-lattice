// The text filter of a column. It writes a `contains` node, and the grid below shows the rows
// that pass. The filter is in the toolbar block. Each render gets a new table, so the filter
// does not stay for the next render.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { TextFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { uiColumn } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

const rows = orderRows(10)

const TextFilterDemo: TOC<{ Args: { label: string } }> = <template>
  <Surface @caption="Type in the filter. The grid shows the rows that pass.">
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
          <TextFilter @column={{uiColumn grid.table "customer"}} />
        </:toolbar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

export const story = {
  name: 'Lattice/UI/Filters/Text',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const value = query(element, 'input[aria-label="Filter value"]')
    await step('"b" keeps the customers that contain a b', async () => {
      await fillIn(value, 'b')
      await until(() => same(rowIds(element), ['o1', 'o6']), 'the rows of Ben')
    })
    await step('"Does not contain" keeps the other 8 rows', async () => {
      await fillIn(query(element, 'select[aria-label="Condition"]'), 'notContains')
      await until(() => rowIds(element).length === 8, '8 rows')
    })
    await step('an empty value removes the filter', async () => {
      await fillIn(value, '')
      await until(() => rowIds(element).length === 10, '10 rows')
    })
  },
}

export const template = <template><TextFilterDemo @label={{story.props.label}} /></template>
