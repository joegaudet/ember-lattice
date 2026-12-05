// LatticeGrid: tree data. The rows have child rows. A parent row has a toggle; Enter on a row
// opens it too. Each level has its `aria-level`. `@tableOptions` gives `getSubRows`, a table
// option that has no grid arg.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, keyOn, query, until } from '../play.ts'
import { TREE, rowFeatures, saleId, treeOptions } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { cell, expect, row, text } from './dom.ts'

const Folders: TOC<{ Args: { label: string } }> = <template>
  <LatticeGrid
    @data={{TREE}}
    @getRowId={{saleId}}
    @features={{rowFeatures}}
    @tableOptions={{treeOptions}}
    @label={{@label}}
    @rowHeight={{32}}
    as |g|
  >
    <g.Column @id="region" @label="Region" @size={{120}} />
    <g.Column @id="city" @label="City" @size={{120}} />
    <g.Column @id="amount" @label="Amount" @size={{100}} @aggregate="sum" />
  </LatticeGrid>
</template>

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
