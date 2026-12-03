// The number filter of a column: a "Between" range and a "Blank" condition. The grid below
// shows the rows that pass. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { NumberFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

class NumberFilterDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(10)
  amount = this.table.getColumn('amount')!

  <template>
    <Surface @caption="Filter the Amount column. The grid shows the rows that pass.">
      <NumberFilter @column={{this.amount}} />
      <div style="block-size: 400px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
      </div>
    </Surface>
  </template>
}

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
