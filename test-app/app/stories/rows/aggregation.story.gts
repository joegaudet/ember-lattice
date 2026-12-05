// LatticeGrid with the server row model: group rows show the sum of the salaries, and the grand
// total is a row pinned to the bottom of the view. `ServerRowModel.forGrid` makes the model from
// the table that the grid makes.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { ServerRowModel } from '@ember-lattice/data'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { peopleSource, serverFeatures } from 'test-app/data/fixtures'
import Surface from '../surface.gts'
import { expect, row, text } from './dom.ts'

class TeamTotals extends Component<{ Args: { label: string } }> {
  byTeam = { grouping: ['team'] }
  model = ServerRowModel.forGrid({
    source: Object.assign(peopleSource(30), { auto: true }),
    blockSize: 20,
    aggregate: [{ column: 'salary', fn: 'sum' }],
  })
  <template>
    <LatticeGrid
      @rowModel={{this.model}}
      @features={{serverFeatures}}
      @initialState={{this.byTeam}}
      @label={{@label}}
      @rowHeight={{32}}
      as |g|
    >
      <g.Column @id="name" @label="Name" @size={{160}} />
      <g.Column @id="team" @label="Team" @size={{100}} />
      <g.Column @id="salary" @label="Salary" @size={{100}} />
    </LatticeGrid>
  </template>
}

export const story = {
  name: 'Lattice/Grid/Rows/Aggregation and totals',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'People' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const salary = (selector: string) => text(element, `${selector} [data-column-id="salary"]`)
    await step('each group row shows the sum of its salaries', async () => {
      await until(() => text(element, `${row(2)} .lt-group-label`) === 'blue (10)', 'the groups')
      // The blue team is persons 2, 5, ... 29: 10 * 1000 + (2 + 5 + ... + 29).
      expect(salary(row(2)) === '10155', `the blue sum (${salary(row(2))})`)
    })
    await step('the grand total row stays at the end of the view', async () => {
      await until(() => salary('.lt-total-row') === '30435', 'the grand total')
      expect(text(element, '.lt-total-row [aria-colindex="1"]') === 'Total', 'the label')
      const footer = query(element, '.lt-footer').getBoundingClientRect()
      const view = query(element, '.lt-scroller').getBoundingClientRect()
      expect(footer.bottom <= view.bottom + 0.5, 'the total row is in view')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Aggregation and totals"
    @caption="The server groups the people by team and sums the salaries. The total row stays."
  >
    <TeamTotals @label={{story.props.label}} />
  </Surface>
</template>
