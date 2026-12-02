// The group filter: on a grid grouped by Customer and City, it shows the filter of a grouped
// column. A select picks the grouped column to filter. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { GroupFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import ListStyles from 'test-app/list/list-styles'
import { makeOrders } from 'test-app/ui/fixtures'
import { rowIds } from './helpers.ts'
import Surface from '../surface.gts'

class GroupFilterDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(10, { grouping: ['customer', 'city'] })

  <template>
    <ListStyles />
    <Surface @caption="The rows are grouped by Customer, then City. Filter a group column.">
      <GroupFilter @table={{this.table}} />
      <div style="block-size: 360px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
      </div>
    </Surface>
  </template>
}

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
