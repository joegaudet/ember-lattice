// A copy that cannot be wrong (ADR 0028): with a slow server, Ctrl+A and Ctrl+C refuse the copy
// of rows that are not loaded, announce the reason and load the rows. The next copy has all the
// rows. The play function sends real ClipboardEvents, as the browser does on Ctrl+C.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { arrayDataSource, InfiniteRowModel } from '@ember-lattice/data'
import type { DataSource } from '@ember-lattice/data'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, query, until } from '../play.ts'
import { makeServerCellTable, people, peopleAllowList } from 'test-app/data/fixtures'
import type { Person } from 'test-app/data/fixtures'
import { cell, clipboard, expect } from './helpers.ts'
import Surface from '../surface.gts'

const ROWS = 300

function slowSource(latency: number): DataSource<Person> {
  const inner = arrayDataSource(people(ROWS), peopleAllowList)
  return {
    capabilities: inner.capabilities,
    getRowId: row => inner.getRowId(row),
    getRows: async (request, signal) => {
      await new Promise(resolve => setTimeout(resolve, latency))
      return inner.getRows(request, signal)
    },
  }
}

class CopyGuardGrid extends Component<{ Args: { label: string; copyLimit: number } }> {
  table = makeServerCellTable()
  model = new InfiniteRowModel({ source: slowSource(150), table: this.table, blockSize: 50 })

  <template>
    <Surface @caption="Press Ctrl+A, then Ctrl+C. The first copy is refused while the rows load.">
      <div style="block-size: 300px">
        <LatticeGrid
          @table={{this.table}}
          @rowModel={{this.model}}
          @label={{@label}}
          @rowHeight={{32}}
          @copyLimit={{@copyLimit}}
        />
      </div>
    </Surface>
  </template>
}

const message = (root: HTMLElement) =>
  query(root, '.lt-live [data-live="message"]').textContent?.trim() ?? ''

export const story = {
  name: 'Lattice/Editing/Copy guard',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'People' },
    copyLimit: { type: 'number', label: 'Copy limit (cells)', defaultValue: 100000 },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a copy of rows that are not loaded is refused and announced', async () => {
      await until(() => cell(element, 0, 'name').textContent?.trim() === 'Person 0', 'row 1 loads')
      const name = cell(element, 0, 'name')
      name.focus()
      await keyOn(name, 'a', { ctrlKey: true })
      const { data, event } = await clipboard('copy')
      expect(event.defaultPrevented, false, 'the grid writes nothing')
      expect(data.getData('text/plain'), '', 'the clipboard is empty')
      expect(
        message(element),
        'Copy refused: some rows are not loaded. Copy again when they load.',
        'the live region',
      )
    })
    await step('after the load, the copy has all rows', async () => {
      let text = ''
      await until(
        () => {
          const target = document.activeElement ?? document.body
          const data = new DataTransfer()
          target.dispatchEvent(
            new ClipboardEvent('copy', { clipboardData: data, bubbles: true, cancelable: true }),
          )
          text = data.getData('text/plain')
          return text !== ''
        },
        'the rows load',
        240,
      )
      expect(text.split('\n').length, ROWS, 'the number of copied rows')
    })
  },
}

export const template = <template>
  <CopyGuardGrid @label={{story.props.label}} @copyLimit={{story.props.copyLimit}} />
</template>
