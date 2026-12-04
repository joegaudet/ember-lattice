// The infinite row model: the grid loads the rows in blocks. A scroll loads the block in view,
// and skeleton cells show while it loads. The server delay control makes the load slower.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { InfiniteRowModel, arrayDataSource } from '@ember-lattice/data'
import type { RowsRequest } from '@ember-lattice/protocol'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import Surface from '../surface.gts'
import { cellText, delayedSource, rowAt, scrollTop } from './fixtures.ts'
import { makeServerRangeTable, people, peopleAllowList } from 'test-app/data/fixtures'

const ROW_H = 32

class InfiniteGrid extends Component<{
  Args: { label: string; delay: number; onRequest: (request: RowsRequest) => unknown }
}> {
  table = makeServerRangeTable()
  model = new InfiniteRowModel({
    source: delayedSource(
      arrayDataSource(people(1000), peopleAllowList),
      () => this.args.delay,
      request => this.args.onRequest(request),
    ),
    table: this.table,
    blockSize: 50,
  })

  <template>
    <div style="block-size: 400px">
      <LatticeGrid
        @table={{this.table}}
        @rowModel={{this.model}}
        @label={{@label}}
        @rowHeight={{ROW_H}}
      />
    </div>
  </template>
}

export const story = {
  name: 'Lattice/Data/Infinite',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'People' },
    delay: { type: 'number', label: 'Server delay (ms)', defaultValue: 500, min: 0, max: 3000 },
  }),
  actions: createStoryActions({
    onRequest: (request: RowsRequest) => `rows ${JSON.stringify(request.range)}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the first block loads: Person 0 is in the first row', async () => {
      await until(() => cellText(element, 2, 'name') === 'Person 0', 'Person 0', 300)
      const grid = query(element, '.lt-grid')
      if (grid.getAttribute('aria-rowcount') !== '1001') throw new Error('the row count')
    })
    await step('a scroll to row 300 shows skeleton cells while the block loads', async () => {
      await scrollTop(query(element, '.lt-scroller'), 300 * ROW_H)
      await until(() => {
        const row = rowAt(element, 302)
        return (
          row?.getAttribute('aria-busy') === 'true' &&
          row.querySelector('.lt-cell[data-loading]') !== null
        )
      }, 'a skeleton row')
    })
    await step('then the block shows its rows, with no skeleton rows', async () => {
      await until(() => cellText(element, 302, 'name') === 'Person 300', 'Person 300', 300)
      await until(
        () => element.querySelector('.lt-body .lt-row[aria-busy]') === null,
        'no skeleton rows',
        300,
      )
    })
    await step('Shift+click extends a cell range from the active cell (ADR 0031)', async () => {
      const at = (row: number, column: string) =>
        query(element, `.lt-body .lt-row[aria-rowindex="${row}"] [data-column-id="${column}"]`)
      const init = { bubbles: true, cancelable: true, button: 0 }
      at(302, 'name').dispatchEvent(new MouseEvent('mousedown', init))
      at(302, 'name').focus()
      document.dispatchEvent(new MouseEvent('mouseup', init))
      at(304, 'salary').dispatchEvent(new MouseEvent('mousedown', { ...init, shiftKey: true }))
      document.dispatchEvent(new MouseEvent('mouseup', init))
      await until(() => at(304, 'salary').getAttribute('aria-selected') === 'true', 'the range')
      if (at(303, 'team').getAttribute('aria-selected') !== 'true')
        throw new Error('a 3 by 3 range')
    })
  },
}

export const template = <template>
  <Surface
    @title="Infinite row model"
    @caption="The grid loads 50 rows at a time. Scroll fast: skeleton cells show until the block loads."
  >
    <InfiniteGrid
      @label={{story.props.label}}
      @delay={{story.props.delay}}
      @onRequest={{story.actions.onRequest}}
    />
  </Surface>
</template>
