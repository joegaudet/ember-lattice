// The status bar under a grid: the total, filtered and selected row counts, and a block for
// more content. The status bar is in the status bar block of the grid. The table starts with a
// filter on Customer and two selected rows.
import type { TOC } from '@ember/component/template-only'
import { Badge } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridFloatingFilter, StatusBar } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { uiTable } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import Surface from '../surface.gts'

const rows = orderRows(20)
const initialState = {
  columnFilters: [{ id: 'customer', value: { column: 'customer', op: 'eq', value: 'Ada' } }],
  rowSelection: { o0: true, o5: true },
}

const StatusBarDemo: TOC<{ Args: { label: string; note: string } }> = <template>
  <Surface @caption="The status bar counts the rows. Change a filter in the filter row.">
    <div style="display: grid; grid-template-rows: 320px auto">
      <LatticeGrid
        @data={{rows}}
        @getRowId={{orderId}}
        @features={{features}}
        @tableOptions={{orderOptions}}
        @initialState={{initialState}}
        @floatingFilter={{GridFloatingFilter}}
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
        <:statusBar as |grid|>
          <StatusBar @table={{uiTable grid.table}}><Badge
              @variant="secondary"
            >{{@note}}</Badge></StatusBar>
        </:statusBar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

export const story = {
  name: 'Lattice/UI/Status bar',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    note: { type: 'string', label: 'Slot text', defaultValue: 'Live data' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const stat = (name: string) =>
      element.querySelector(`[data-stat="${name}"]`)?.textContent?.trim()
    await step('it counts the total, filtered and selected rows', async () => {
      await until(
        () =>
          stat('total') === 'Total: 20' &&
          stat('filtered') === 'Filtered: 4' &&
          stat('selected') === 'Selected: 2',
        'the three counts',
      )
    })
    await step('a new filter changes the filtered count', async () => {
      await fillIn(query(element, '.lt-floating-row [data-column-id="amount"] input'), '>= 100')
      await until(() => stat('filtered') === 'Filtered: 2', 'Filtered: 2')
    })
    await step('the block shows the slot content', () => {
      query(element, '.lt-status-bar [data-slot="badge"]')
    })
  },
}

export const template = <template>
  <StatusBarDemo @label={{story.props.label}} @note={{story.props.note}} />
</template>
