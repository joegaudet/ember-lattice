// The cursor row model: keyset paging in two directions. The grid starts at a cursor in the
// middle of the data (as a chat opens at the last read message). It loads the rows after the
// cursor, then the rows before it, and a scroll loads the next page after the last row. The grid
// makes its table from the declarations, and `CursorRowModel.forGrid` makes the model from it.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { CursorRowModel, arrayDataSource } from '@ember-lattice/data'
import type { RowsRequest } from '@ember-lattice/protocol'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import Surface from '../surface.gts'
import { cellText, delayedSource, scrollTop } from './fixtures.ts'
import { people, peopleAllowList, serverFeatures } from 'test-app/data/fixtures'

const ROW_H = 32
const one = <T,>(value: T) => [value]

class CursorGrid extends Component<{
  Args: { label: string; start: number; onRequest: (request: RowsRequest) => unknown }
}> {
  // The cursor is the JSON tuple of the sort values: here, the key.
  model = CursorRowModel.forGrid({
    source: delayedSource(
      arrayDataSource(people(200), peopleAllowList),
      () => 50,
      request => this.args.onRequest(request),
    ),
    blockSize: 20,
    start: { after: `[${this.args.start}]` },
  })

  <template>
    <div style="block-size: 400px">
      <LatticeGrid
        @rowModel={{this.model}}
        @features={{serverFeatures}}
        @label={{@label}}
        @rowHeight={{ROW_H}}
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
  name: 'Lattice/Data/Cursor',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'People' },
    start: { type: 'number', label: 'Start after id', defaultValue: 99, min: 0, max: 199 },
  }),
  actions: createStoryActions({
    onRequest: (request: RowsRequest) => `page ${JSON.stringify(request.range)}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the pages before the start cursor load up to the first row', async () => {
      await until(() => cellText(element, 2, 'name') === 'Person 0', 'Person 0', 300)
      // The last page is not known yet, so the row count is -1.
      const count = query(element, '.lt-grid').getAttribute('aria-rowcount')
      if (count !== '-1') throw new Error(`the row count is ${count}`)
    })
    await step('a scroll past the loaded rows loads the next page after the cursor', async () => {
      const scroller = query(element, '.lt-scroller')
      await until(
        () => {
          void scrollTop(scroller, 140 * ROW_H)
          return cellText(element, 152, 'name') === 'Person 150'
        },
        'Person 150',
        300,
      )
    })
  },
}

export const template = <template>
  <Surface
    @title="Cursor paging"
    @caption="The grid starts at a cursor in the middle of the data, and loads pages in both directions."
  >
    {{! A new start cursor makes a new row model. }}
    {{#each (one story.props.start) as |start|}}
      <CursorGrid
        @label={{story.props.label}}
        @start={{start}}
        @onRequest={{story.actions.onRequest}}
      />
    {{/each}}
  </Surface>
</template>
