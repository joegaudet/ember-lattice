// The columns panel of the side bar: a tree of the columns. A click on an item hides the column,
// and Alt+ArrowDown moves it. The grid beside the panel follows. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { SideBar } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, keyOn, query, until } from '../play.ts'
import ListStyles from 'test-app/list/list-styles'
import { makeOrders } from 'test-app/ui/fixtures'
import { same, untilShow } from './helpers.ts'
import Surface from '../surface.gts'

class ColumnsPanelDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(10)

  <template>
    <ListStyles />
    <Surface @caption="Click a column in the panel to hide it. Alt+ArrowDown moves it.">
      <div style="block-size: 400px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}}>
          <:sideBar><SideBar @table={{this.table}} @defaultPanel="columns" /></:sideBar>
        </LatticeGrid>
      </div>
    </Surface>
  </template>
}

const item = (id: string) => `[role="treeitem"][data-column-id="${id}"]`
const leafHeaders = (root: HTMLElement) =>
  ['customer', 'city', 'amount', 'placed', 'sku'].filter(
    id => root.querySelector(`.lt-header-cell[data-column-id="${id}"]`) !== null,
  )
// A placeholder header cell over a column has the id of the column too, so take each id once.
const headerOrder = (root: HTMLElement) => [
  ...new Set(
    Array.from(root.querySelectorAll('.lt-header-cell[data-column-id]'))
      .map(el => el.getAttribute('data-column-id') ?? '')
      .filter(id => ['customer', 'city', 'amount', 'placed', 'sku'].includes(id)),
  ),
]

export const story = {
  name: 'Lattice/UI/Side bar/Columns panel',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a click on City hides the City column', async () => {
      await until(() => element.querySelector(item('city')) !== null, 'the tree')
      await click(query(element, `${item('city')} .lt-columns-label`))
      await until(() => !leafHeaders(element).includes('city'), 'no City header')
      if (query(element, item('city')).getAttribute('aria-checked') !== 'false') {
        throw new Error('City is still checked')
      }
    })
    await step('a second click shows it again', async () => {
      await click(query(element, `${item('city')} .lt-columns-label`))
      await until(() => leafHeaders(element).includes('city'), 'the City header')
    })
    await step('Alt+ArrowDown moves Customer after City', async () => {
      const customer = query(element, item('customer'))
      customer.focus()
      await keyOn(customer, 'ArrowDown', { altKey: true })
      await untilShow(
        // The grid renders only the columns in view, so check the first three.
        () => same(headerOrder(element).slice(0, 3), ['city', 'customer', 'amount']),
        () => `the new column order (${headerOrder(element).join(', ')})`,
      )
    })
  },
}

export const template = <template><ColumnsPanelDemo @label={{story.props.label}} /></template>
