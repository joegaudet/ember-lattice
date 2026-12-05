// The group filter: on a grid grouped by Customer and City, it shows the filter of a grouped
// column. A select picks the grouped column to filter. The filter is in the toolbar block of
// the grid. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { GroupFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import ListStyles from 'test-app/list/list-styles'
import { uiTable } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds } from './helpers.ts'
import Surface from '../surface.gts'

const rows = orderRows(10)
const initialState = { grouping: ['customer', 'city'] }

const GroupFilterDemo: TOC<{ Args: { label: string } }> = <template>
  <ListStyles />
  <Surface @caption="The rows are grouped by Customer, then City. Filter a group column.">
    <div style="display: grid; grid-template-rows: auto 360px">
      <LatticeGrid
        @data={{rows}}
        @getRowId={{orderId}}
        @features={{features}}
        @tableOptions={{orderOptions}}
        @initialState={{initialState}}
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
          <GroupFilter @table={{uiTable grid.table}} />
        </:toolbar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

const bodyText = (root: HTMLElement) => root.querySelector('.lt-body')?.textContent ?? ''

export const story = {
  name: 'Lattice/UI/Filters/Group filter',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the filter starts on the first grouped column, Customer', async () => {
      await until(() => rowIds(element).length === 5, 'a group row for each customer')
      const select = query<HTMLSelectElement>(element, 'select[aria-label="Filter column"]')
      if (select.value !== 'customer') throw new Error(`the filter column is ${select.value}`)
    })
    await step('"b" leaves one group: Ben', async () => {
      await fillIn(query(element, 'input[aria-label="Filter value"]'), 'b')
      await until(
        () => rowIds(element).length === 1 && bodyText(element).includes('Ben'),
        'the Ben group only',
      )
    })
    await step('the select picks City, and the set filter of City shows', async () => {
      await fillIn(query(element, 'select[aria-label="Filter column"]'), 'city')
      await until(() => element.querySelector('[aria-label="Filter City"]') !== null, 'City')
    })
  },
}

export const template = <template><GroupFilterDemo @label={{story.props.label}} /></template>
