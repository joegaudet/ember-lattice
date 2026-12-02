// LatticeGrid: tree data. The rows have child rows. A parent row has a toggle; Enter on a row
// opens it too. Each level has its `aria-level`.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, keyOn, query, until } from '../play.ts'
import { makeSalesTable, TREE } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { cell, expect, row, text } from './dom.ts'

class Folders extends Component<{ Args: { label: string } }> {
  table = makeSalesTable({ data: TREE })
  <template><LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} /></template>
}

export const story = {
  name: 'Lattice/Grid/Rows/Tree data',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Folders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const level = (aria: number) => query(element, row(aria)).getAttribute('aria-level')
    await step('a parent row has a toggle, a leaf row has none', async () => {
      await until(() => element.querySelector(row(3)) !== null, 'the rows')
      expect(level(2) === '1', 'Root A is at level 1')
      expect(text(element, cell(2, 1)) === 'Root A', 'a tree row shows its value')
      expect(element.querySelector(`${cell(3, 1)} .lt-group-toggle`) === null, 'Root B is a leaf')
    })
    await step('the toggle opens Root A, and Enter opens Child A1', async () => {
      await click(query(element, `${cell(2, 1)} .lt-group-toggle`))
      await until(() => level(3) === '2', 'Child A1 at level 2')
      expect(text(element, cell(3, 1)) === 'Child A1', 'the first child')
      const child = query(element, cell(3, 1))
      child.focus()
      await keyOn(child, 'Enter')
      await until(() => element.querySelector(row(4)) !== null && level(4) === '3', 'the leaf')
      expect(text(element, cell(4, 1)) === 'Leaf', 'the grandchild')
      expect(text(element, cell(3, 3)) === '2', 'a tree row is not aggregated')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Tree data"
    @caption="The rows have child rows. Use the toggle, or press Enter on a parent row."
  >
    <Folders @label={{story.props.label}} />
  </Surface>
</template>
