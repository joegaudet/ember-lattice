// The filters panel of the side bar: the filter of each column, in one panel. A tab opens the
// panel, and a second click on the tab closes it. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { SideBar } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, fillIn, query, until } from '../play.ts'
import ListStyles from 'test-app/list/list-styles'
import { makeOrders } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

class FiltersPanelDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(10)

  <template>
    <ListStyles />
    <Surface @caption="Open the Filters tab of the side bar to filter each column.">
      <div style="block-size: 420px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}}>
          <:sideBar><SideBar @table={{this.table}} /></:sideBar>
        </LatticeGrid>
      </div>
    </Surface>
  </template>
}

const open = '[role="tabpanel"]:not([hidden])'

export const story = {
  name: 'Lattice/UI/Side bar/Filters panel',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const tab = query(element, '[role="tab"][data-panel="filters"]')
    await step('the Filters tab opens the filter of each column', async () => {
      if (element.querySelector(open)) throw new Error('a panel is open at first')
      await click(tab)
      await until(
        () =>
          element.querySelector(`${open} [aria-label="Filter Customer"]`) !== null &&
          element.querySelector(`${open} [aria-label="Filter City"]`) !== null,
        'the Customer and City filters',
      )
    })
    await step('"b" in the Customer filter keeps the rows of Ben', async () => {
      const value = `${open} [role="group"][aria-label="Filter Customer"] input[aria-label="Filter value"]`
      await fillIn(query(element, value), 'b')
      await until(() => same(rowIds(element), ['o1', 'o6']), 'the rows of Ben')
    })
    await step('a second click on the tab closes the panel; the filter stays', async () => {
      await click(tab)
      await until(() => element.querySelector(open) === null, 'the panel closes')
      await until(() => same(rowIds(element), ['o1', 'o6']), 'the rows of Ben')
    })
  },
}

export const template = <template><FiltersPanelDemo @label={{story.props.label}} /></template>
