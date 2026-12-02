// The column menu in each header: sort, pin, group by, hide and "Filter…". Enter or a click on
// the menu button opens it. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, fillIn, keyOn, press, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import { menuItem, noPopup, rowIds, same, texts } from './helpers.ts'
import Surface from '../surface.gts'

class ColumnMenuDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(10, undefined, { headerMenus: true })

  <template>
    <Surface @caption="Each header has a column menu. Press F2 on a header to reach it.">
      <div style="block-size: 400px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
      </div>
    </Surface>
  </template>
}

const header = '.lt-header-cell[data-column-id="amount"]'
const trigger = `${header} .lt-header-slot button[aria-label="Amount column menu"]`

export const story = {
  name: 'Lattice/UI/Column menu',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const choose = async (label: string) => {
      await keyOn(query(element, trigger), 'Enter')
      await until(() => menuItem(label) !== undefined, `the menu item ${label}`)
      await click(menuItem(label)!)
    }
    await step('the menu lists the column actions', async () => {
      await keyOn(query(element, trigger), 'Enter')
      await until(() => document.querySelector('[role="menu"]') !== null, 'the menu')
      const want = ['Sort ascending', 'Sort descending', 'Clear sort', 'Pin to start']
      const got = texts(document, '[role^="menuitem"]')
      if (!same(got.slice(0, 4), want)) throw new Error(`the menu items: ${got.join(', ')}`)
      await press('Escape')
      await until(noPopup, 'the menu closes')
    })
    await step('"Sort descending" sorts the column', async () => {
      await choose('Sort descending')
      await until(noPopup, 'the menu closes')
      await until(
        () => query(element, header).getAttribute('aria-sort') === 'descending',
        'the descending sort',
      )
    })
    await step('"Filter…" opens the number filter in a popover', async () => {
      await choose('Filter…')
      const input = '[role="dialog"] input[aria-label="Filter value"]'
      await until(() => document.querySelector(input) !== null, 'the filter popover')
      await fillIn(document.querySelector(input)!, '30')
      await until(() => same(rowIds(element), ['o3']), 'the row o3')
    })
    await step('Escape closes the popover, and the filter stays', async () => {
      await press('Escape')
      await until(noPopup, 'the popover closes')
      await until(() => same(rowIds(element), ['o3']), 'the row o3')
    })
  },
}

export const template = <template><ColumnMenuDemo @label={{story.props.label}} /></template>
