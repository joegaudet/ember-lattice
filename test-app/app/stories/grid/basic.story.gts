// LatticeGrid: 1,000 rows and 12 columns, with a selection column and a pinned first column.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows, valueIn } from 'test-app/grid/fixtures'

const rows = demoRows(1000)
const orderColumns = demoColumns(3, 1)
const otherColumns = demoColumns(12, 3)
const initialState = { columnPinning: { start: ['__lattice_select', 'c0'], end: [] } }

export const story = {
  name: 'Lattice/Grid/Basic',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    density: {
      type: 'select',
      label: 'Density',
      defaultValue: 'normal',
      options: ['compact', 'normal', 'comfortable'],
    },
  }),
  actions: createStoryActions({
    onCellActivate: ({ row, column }: { row: { id: string }; column: { id: string } }) =>
      `activate ${row.id} ${column.id}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    const header = query(element, '.lt-header-cell[data-column-id="c1"]')
    await step('a click on the header of Column 1 sorts it', async () => {
      header.click()
      await until(() => (header.getAttribute('aria-sort') ?? 'none') !== 'none', 'the sort')
    })
  },
}

export const template = <template>
  <div style="block-size: 400px; inline-size: 100%">
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @initialState={{initialState}}
      @label={{story.props.label}}
      @density={{story.props.density}}
      @onCellActivate={{story.actions.onCellActivate}}
      as |g|
    >
      <g.SelectionColumn />
      <g.ColumnGroup @id="order" @label="Order" as |order|>
        <order.Column
          @id="c0"
          @label="Column 0"
          @value={{valueIn 0}}
          @size={{100}}
          @align="end"
          @sortable={{true}}
        />
        {{#each orderColumns as |c|}}
          <order.Column
            @id={{c.id}}
            @label={{c.label}}
            @value={{c.value}}
            @size={{100}}
            @sortable={{true}}
          />
        {{/each}}
      </g.ColumnGroup>
      {{#each otherColumns as |c|}}
        <g.Column
          @id={{c.id}}
          @label={{c.label}}
          @value={{c.value}}
          @size={{100}}
          @sortable={{true}}
        />
      {{/each}}
    </LatticeGrid>
  </div>
</template>
