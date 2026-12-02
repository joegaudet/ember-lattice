// The cell context menu: a right click on a cell opens `GridContextMenu`. Its items pin and
// group the column of the cell. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridContextMenu } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import { contextMenuOn, menuItem, noPopup, same, texts } from './helpers.ts'
import Surface from '../surface.gts'

class ContextMenuDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(5)

  <template>
    <Surface @caption="Right-click a cell, or press Shift+F10, to open the menu.">
      <div style="block-size: 300px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}}>
          <:contextMenu as |menu|><GridContextMenu @menu={{menu}} /></:contextMenu>
        </LatticeGrid>
      </div>
    </Surface>
  </template>
}

const cell = '.lt-body .lt-row[data-row-id="o1"] > [data-column-id="customer"]'

export const story = {
  name: 'Lattice/UI/Context menu',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a right click on a cell opens the menu, outside the grid', async () => {
      await contextMenuOn(query(element, cell))
      await until(() => document.querySelector('[role="menu"]') !== null, 'the menu')
      const menu = document.querySelector('[role="menu"]')!
      if (menu.closest('[role="grid"]')) throw new Error('the menu is in the grid')
      const want = ['Copy', 'Copy with headers', 'Paste', 'Pin to start', 'Pin to end', 'No pin']
      const got = texts(document, '[role^="menuitem"]')
      if (!same(got.slice(0, 6), want)) throw new Error(`menu items: ${got.join(', ')}`)
    })
    await step('"Pin to end" pins the Customer column and closes the menu', async () => {
      await click(menuItem('Pin to end')!)
      await until(noPopup, 'the menu closes')
      await until(
        () => element.querySelector(`${cell}[data-pinned="end"]`) !== null,
        'the pinned cell',
      )
    })
    await step('"Group by Customer" groups the rows', async () => {
      await contextMenuOn(query(element, cell))
      await until(() => menuItem('Group by Customer') !== undefined, 'the menu')
      await click(menuItem('Group by Customer')!)
      await until(noPopup, 'the menu closes')
      await until(() => query(element, '.lt-grid').getAttribute('aria-rowcount') !== '8', 'groups')
    })
  },
}

export const template = <template><ContextMenuDemo @label={{story.props.label}} /></template>
