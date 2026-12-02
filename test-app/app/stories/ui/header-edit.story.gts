// Header edit: `EditableHeader` in the header label slot. Its button (or F2) opens an input,
// Enter renames the column and Escape cancels. The rename does not sort the grid.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import {
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditableHeader } from '@ember-lattice/ui'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, fillIn, keyOn, query, until } from '../play.ts'
import Surface from '../surface.gts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

interface Person {
  name: string
}

type OnRename = (id: string, name: string) => unknown

function makeTable(onRename: OnRename) {
  const columns: Array<ColumnDef<typeof features, Person>> = [
    {
      id: 'name',
      header: 'Name',
      accessorKey: 'name',
      sortFn: 'basic',
      meta: { lattice: { headerLabel: EditableHeader }, latticeUi: { onRename } },
    },
  ]
  return constructTable({ features, columns, data: [{ name: 'Ada' }, { name: 'Ben' }] })
}

class HeaderEditDemo extends Component<{ Args: { label: string; onRename: OnRename } }> {
  @tracked renamed = 'none'

  rename = (id: string, name: string) => {
    this.renamed = `${id} = ${name}`
    this.args.onRename(id, name)
  }

  table = makeTable(this.rename)

  <template>
    <Surface @caption="Click the pencil in the header, or press F2, to rename the column.">
      <p style="margin: 0; font-size: 0.875rem">Last rename:
        <output class="story-last-rename">{{this.renamed}}</output></p>
      <div style="block-size: 200px">
        <LatticeGrid @table={{this.table}} @label={{@label}} />
      </div>
    </Surface>
  </template>
}

const button = '.lt-header-cell button[aria-label="Rename Name"]'
const input = '.lt-header-cell input[aria-label="Column name"]'

export const story = {
  name: 'Lattice/UI/Header edit',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'People' },
  }),
  actions: createStoryActions({
    onRename: (id: string, name: string) => `rename ${id} to ${name}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    const last = () => element.querySelector('.story-last-rename')?.textContent?.trim()
    await step('the button opens an input with the name', async () => {
      await click(query(element, button))
      await until(() => document.activeElement === element.querySelector(input), 'the input')
      const value = query<HTMLInputElement>(element, input).value
      if (value !== 'Name') throw new Error(`the input value is ${value}`)
    })
    await step('Enter renames, closes the input and does not sort', async () => {
      await fillIn(query(element, input), 'Full name')
      await keyOn(query(element, input), 'Enter')
      await until(() => last() === 'name = Full name', 'the rename')
      await until(() => element.querySelector(input) === null, 'the input closes')
      if (document.activeElement !== element.querySelector(button)) {
        throw new Error('the focus did not go back to the button')
      }
      const sort = query(element, '.lt-header-cell').getAttribute('aria-sort')
      if (sort !== 'none') throw new Error(`the grid sorted: ${sort}`)
    })
    await step('F2 opens the input, and Escape cancels', async () => {
      await keyOn(query(element, button), 'F2')
      await until(() => element.querySelector(input) !== null, 'the input')
      await fillIn(query(element, input), 'Other')
      await keyOn(query(element, input), 'Escape')
      await until(() => element.querySelector(input) === null, 'the input closes')
      if (last() !== 'name = Full name') throw new Error('Escape renamed the column')
    })
  },
}

export const template = <template>
  <HeaderEditDemo @label={{story.props.label}} @onRename={{story.actions.onRename}} />
</template>
