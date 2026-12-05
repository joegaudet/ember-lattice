// The set filter of a column: the distinct values with their counts, each with a check. A click
// on a value removes its rows, and the search narrows the list. The filter is in the toolbar
// block of the grid. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { SetFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, fillIn, query, until } from '../play.ts'
import ListStyles from 'test-app/list/list-styles'
import { uiColumn } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds, same, texts, untilShow } from './helpers.ts'
import Surface from '../surface.gts'

const rows = orderRows(12)

const SetFilterDemo: TOC<{ Args: { label: string } }> = <template>
  <ListStyles />
  <Surface @caption="Clear a city to remove its rows. The search narrows the list.">
    <div style="display: grid; grid-template-rows: auto 460px">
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
          <SetFilter @column={{uiColumn grid.table "city"}} />
        </:toolbar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

const options = (root: HTMLElement) =>
  texts(root, '[role="option"]').map(t => t.replace(/\s+/g, ' '))

export const story = {
  name: 'Lattice/UI/Filters/Set',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the values show with their counts, all selected', async () => {
      const want = ['(Blanks) (3)', 'Lima (3)', 'Oslo (3)', 'Paris (3)']
      await untilShow(
        () => same(options(element), want),
        () => `the options (${options(element).join(', ')})`,
      )
      if (element.querySelectorAll('[role="option"][aria-selected="true"]').length !== 4) {
        throw new Error('not all values are selected')
      }
    })
    await step('a click on Paris removes its 3 rows', async () => {
      await click(query(element, '[role="option"][data-item-id="Paris"]'))
      await until(() => rowIds(element).length === 9, '9 rows')
      if (rowIds(element).includes('o1')) throw new Error('o1 is in Paris')
    })
    await step('the search narrows the list to Lima', async () => {
      await fillIn(query(element, 'input[aria-label="Search values"]'), 'li')
      await until(() => same(options(element), ['Lima (3)']), 'only Lima')
    })
  },
}

export const template = <template><SetFilterDemo @label={{story.props.label}} /></template>
