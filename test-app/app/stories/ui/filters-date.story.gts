// The date filter of a column: a date input that writes an ISO date. The grid below shows the
// rows that pass. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { DateFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

class DateFilterDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(28)
  placed = this.table.getColumn('placed')!

  <template>
    <Surface @caption="Filter the Placed column by date. The grid shows the rows that pass.">
      <DateFilter @column={{this.placed}} />
      <div style="block-size: 400px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
      </div>
    </Surface>
  </template>
}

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
