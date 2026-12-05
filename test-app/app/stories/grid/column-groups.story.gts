// Column groups: the group headers "Order" and "Amounts" are in a header row above the column
// headers. A group header spans its columns with `aria-colspan`.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expectEqual, expectTrue, headerIds } from './helpers.ts'

const rows = demoRows(20)
const order = demoColumns(2)
const amounts = demoColumns(4, 2)
const rest = demoColumns(5, 4)

export const story = {
  name: 'Lattice/Grid/Columns/Groups',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the groups make a second header row', async () => {
      const rows = element.querySelectorAll('.lt-header .lt-header-row')
      expectEqual(rows.length, 2, 'two header rows')
      expectEqual(query(element, '.lt-grid').getAttribute('aria-rowcount'), '22', 'aria-rowcount')
      expectEqual(
        headerIds(element, '.lt-header-row[aria-rowindex="2"]'),
        ['c0', 'c1', 'c2', 'c3', 'c4'],
        'the column headers',
      )
    })
    await step('a group header spans its columns', async () => {
      const groups = Array.from(
        element.querySelectorAll<HTMLElement>('.lt-header-row[aria-rowindex="1"] .lt-header-cell'),
      )
      expectEqual(
        groups.map(g => [g.textContent?.trim(), g.getAttribute('aria-colspan')]),
        [
          ['Order', '2'],
          ['Amounts', '2'],
        ],
        'the group headers',
      )
      expectEqual(groups[0]?.offsetWidth, 200, 'the group is as wide as its two columns')
      const leaf = query(element, '.lt-header-row[aria-rowindex="2"] [data-column-id="c0"]')
      const gap = leaf.getBoundingClientRect().top - groups[0]!.getBoundingClientRect().bottom
      expectTrue(Math.abs(gap) < 1, 'the column headers are under the group row')
    })
  },
}

export const template = <template>
  <Surface @height="360px" @caption="Group headers span their columns. Column 4 has no group.">
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      as |g|
    >
      <g.ColumnGroup @id="order" @label="Order" as |group|>
        {{#each order as |c|}}
          <group.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} @size={{100}} />
        {{/each}}
      </g.ColumnGroup>
      <g.ColumnGroup @id="amounts" @label="Amounts" as |group|>
        {{#each amounts as |c|}}
          <group.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} @size={{100}} />
        {{/each}}
      </g.ColumnGroup>
      {{#each rest as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} @size={{100}} />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
