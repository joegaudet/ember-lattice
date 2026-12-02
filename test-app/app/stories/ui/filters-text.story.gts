// The text filter of a column. It writes a `contains` node, and the grid below shows the rows
// that pass. Each render gets a new table, so the filter does not stay for the next render.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { TextFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

class TextFilterDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(10)
  customer = this.table.getColumn('customer')!

  <template>
    <Surface @caption="Type in the filter. The grid shows the rows that pass.">
      <TextFilter @column={{this.customer}} />
      <div style="block-size: 400px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
      </div>
    </Surface>
  </template>
}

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
