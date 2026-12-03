// Sorting: a click on a header sorts by that column, and a Shift+click adds a column to the
// sort. The header shows the direction in `aria-sort`, and a badge shows the sort. Each render
// gets a new table, so a sort does not stay for the next render.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { Badge } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, until } from '../play.ts'
import { makeTable } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expectEqual, firstText, headerCell, sortOf } from './helpers.ts'

class SortingGrid extends Component<{ Args: { label: string } }> {
  table = makeTable({ rowCount: 50, colCount: 4 })

  get summary() {
    const sorting = this.table.atoms.sorting.get()
    if (sorting.length === 0) return 'Not sorted'
    return sorting
      .map(s => `Column ${s.id.slice(1)} ${s.desc ? 'descending' : 'ascending'}`)
      .join(', then ')
  }

  <template>
    <Surface
      @height="360px"
      @caption="Click a header to sort. Shift+click a header to add it to the sort."
    >
      <:toolbar>
        <Badge @variant="secondary" data-test-sort-summary>{{this.summary}}</Badge>
      </:toolbar>
      <:default>
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
      </:default>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Grid/Sorting',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a click sorts a number column descending, and the rows follow', async () => {
      expectEqual(sortOf(element, 'c0'), 'none', 'no sort at the start')
      await click(headerCell(element, 'c0'))
      await until(() => sortOf(element, 'c0') === 'descending', 'aria-sort descending')
      await until(() => firstText(element, 'c0') === '49', 'row 49 is first')
    })
    await step('a second click sorts ascending', async () => {
      await click(headerCell(element, 'c0'))
      await until(() => sortOf(element, 'c0') === 'ascending', 'aria-sort ascending')
      await until(() => firstText(element, 'c0') === '0', 'row 0 is first')
    })
    await step('Shift+click adds a second column to the sort', async () => {
      await click(headerCell(element, 'c1'))
      await click(headerCell(element, 'c2'), { shiftKey: true })
      await until(
        () => sortOf(element, 'c1') === 'ascending' && sortOf(element, 'c2') === 'ascending',
        'two sorted columns',
      )
      expectEqual(sortOf(element, 'c0'), 'none', 'the first sort is gone')
      const badge = element.querySelector('[data-test-sort-summary]')?.textContent?.trim()
      expectEqual(badge, 'Column 1 ascending, then Column 2 ascending', 'the badge')
    })
  },
}

export const template = <template><SortingGrid @label={{story.props.label}} /></template>
