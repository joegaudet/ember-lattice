// The quick filter: a search input that writes the global filter after a short wait. It keeps
// the advanced filter of the table (amount < 200). The input is in the toolbar block of the
// grid. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { QuickFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { uiTable } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

const rows = orderRows(40)
// The advanced filter goes in the initial state: a write in the render is not permitted.
const initialState = {
  globalFilter: { advanced: { column: 'amount', op: 'lt', value: 200 } },
}

const QuickFilterDemo: TOC<{ Args: { label: string; debounce: number } }> = <template>
  <Surface @caption="Search all columns. An advanced filter (Amount < 200) also applies.">
    <div style="display: grid; grid-template-rows: auto 400px">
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
          <QuickFilter @table={{uiTable grid.table}} @debounce={{@debounce}} />
        </:toolbar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

export const story = {
  name: 'Lattice/UI/Quick filter',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    debounce: {
      type: 'number',
      label: 'Debounce (ms)',
      defaultValue: 100,
      min: 0,
      max: 1000,
      step: 50,
    },
  }),
  play: async ({ element, step }: PlayContext) => {
    const input = query(element, 'input[type="search"]')
    await step('the input has a name', () => {
      const name = input.getAttribute('aria-label')
      if (name !== 'Search all columns') throw new Error(`the input name is ${name}`)
    })
    await step('"ada" keeps the rows of Ada with an amount under 200', async () => {
      await fillIn(input, 'ada')
      await until(() => same(rowIds(element), ['o0', 'o5', 'o10', 'o15']), 'the rows of Ada')
    })
  },
}

export const template = <template>
  <QuickFilterDemo @label={{story.props.label}} @debounce={{story.props.debounce}} />
</template>
