// The server row model: the server groups the rows. A group row loads its rows only when it
// expands, and each group has its own block cache. The aggregates show in the group rows, and
// the grand total row stays at the bottom of the view. `@initialState` gives the grouping, and
// `ServerRowModel.forGrid` makes the model from the table that the grid makes.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { ServerRowModel } from '@ember-lattice/data'
import type { RowsRequest } from '@ember-lattice/protocol'
import { arrayDataSource } from '@ember-lattice/data'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import Surface from '../surface.gts'
import { cellText, delayedSource, rowAt } from './fixtures.ts'
import { people, peopleAllowList, serverFeatures } from 'test-app/data/fixtures'

/** A list of one value: `#each` over it makes a new component when the value changes. */
const one = <T,>(value: T) => [value]

class ServerGrid extends Component<{
  Args: { label: string; grouping: string; delay: number; onRequest: (r: RowsRequest) => unknown }
}> {
  initialState = { grouping: this.args.grouping === 'none' ? [] : [this.args.grouping] }
  model = ServerRowModel.forGrid({
    source: delayedSource(
      arrayDataSource(people(30), peopleAllowList),
      () => this.args.delay,
      request => this.args.onRequest(request),
    ),
    blockSize: 20,
    aggregate: [{ column: 'salary', fn: 'sum' }],
  })

  <template>
    <div style="block-size: 320px">
      <LatticeGrid
        @rowModel={{this.model}}
        @features={{serverFeatures}}
        @initialState={{this.initialState}}
        @label={{@label}}
        @rowHeight={{32}}
        as |g|
      >
        <g.Column @id="name" @label="Name" @size={{160}} />
        <g.Column @id="team" @label="Team" @size={{100}} />
        <g.Column @id="salary" @label="Salary" @size={{100}} />
      </LatticeGrid>
    </div>
  </template>
}

export const story = {
  name: 'Lattice/Data/Server',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'People' },
    grouping: {
      type: 'select',
      label: 'Group by',
      defaultValue: 'team',
      options: ['team', 'none'],
    },
    delay: { type: 'number', label: 'Server delay (ms)', defaultValue: 100, min: 0, max: 2000 },
  }),
  actions: createStoryActions({
    onRequest: (request: RowsRequest) => `rows ${JSON.stringify(request.group ?? null)}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the server sends one group row for each team, with the salary sum', async () => {
      await until(() => rowAt(element, 2)?.getAttribute('aria-expanded') === 'false', 'groups')
      const label = query(element, '.lt-body .lt-row[aria-rowindex="2"] .lt-group-label')
      if (label.textContent?.trim() !== 'blue (10)') throw new Error(`label ${label.textContent}`)
      // The blue team is Person 2, 5, ... 29: 10 rows with a salary of 1000 + id.
      if (cellText(element, 2, 'salary') !== '10155') {
        throw new Error(`blue sum ${cellText(element, 2, 'salary')}`)
      }
    })
    await step('the grand total row shows the sum of all the rows', async () => {
      await until(
        () =>
          element.querySelector('.lt-total-row [data-column-id="salary"]')?.textContent?.trim() ===
          '30435',
        'the grand total',
      )
    })
    await step('a click on the toggle loads the rows of the blue group', async () => {
      await click(query(element, '.lt-body .lt-row[aria-rowindex="2"] .lt-group-toggle'))
      await until(() => cellText(element, 3, 'name') === 'Person 2', 'the first blue row', 120)
      if (rowAt(element, 3)?.getAttribute('aria-level') !== '2') throw new Error('level 2')
      if (rowAt(element, 2)?.getAttribute('aria-expanded') !== 'true') throw new Error('expanded')
    })
  },
}

export const template = <template>
  <Surface
    @title="Server row model"
    @caption="The server groups the rows. A group loads its rows when it expands. The total row stays at the bottom."
  >
    {{! A new grouping makes a new grid, with a new table and row model. }}
    {{#each (one story.props.grouping) as |grouping|}}
      <ServerGrid
        @label={{story.props.label}}
        @grouping={{grouping}}
        @delay={{story.props.delay}}
        @onRequest={{story.actions.onRequest}}
      />
    {{/each}}
  </Surface>
</template>
