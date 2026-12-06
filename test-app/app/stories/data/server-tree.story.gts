// Server-side tree data: the server row model loads the children of a tree row when the row
// expands. Each level has its own block cache, and the request holds the path of keys.
// `ServerRowModel.forGrid` makes the model from the table that the grid makes.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { ServerRowModel, arrayDataSource } from '@ember-lattice/data'
import type { RowsRequest } from '@ember-lattice/protocol'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, until } from '../play.ts'
import Surface from '../surface.gts'
import { cellText, delayedSource, folderAllowList, folders, rowAt } from './fixtures.ts'
import { serverFeatures } from 'test-app/data/fixtures'

class FolderGrid extends Component<{
  Args: { label: string; delay: number; onRequest: (request: RowsRequest) => unknown }
}> {
  model = ServerRowModel.forGrid({
    source: delayedSource(
      arrayDataSource(folders, folderAllowList),
      () => this.args.delay,
      request => this.args.onRequest(request),
    ),
    blockSize: 20,
    tree: { key: 'id', label: 'name' },
  })

  <template>
    <div style="block-size: 320px">
      <LatticeGrid
        @rowModel={{this.model}}
        @features={{serverFeatures}}
        @label={{@label}}
        @rowHeight={{32}}
        as |g|
      >
        <g.Column @id="name" @label="Name" @size={{200}} />
        <g.Column @id="size" @label="Size" @size={{100}} />
      </LatticeGrid>
    </div>
  </template>
}

export const story = {
  name: 'Lattice/Data/Server tree',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Folders' },
    delay: { type: 'number', label: 'Server delay (ms)', defaultValue: 100, min: 0, max: 2000 },
  }),
  actions: createStoryActions({
    onRequest: (request: RowsRequest) => `children of ${JSON.stringify(request.tree?.keys)}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    const label = (ariaRow: number) =>
      rowAt(element, ariaRow)?.querySelector('.lt-group-label')?.textContent?.trim()
    const toggle = async (ariaRow: number) => {
      const button = rowAt(element, ariaRow)?.querySelector('.lt-group-toggle')
      if (!button) throw new Error(`no toggle in row ${ariaRow}`)
      await click(button)
    }
    await step('the roots load first; a row with children shows their count', async () => {
      await until(() => label(3) === 'src (2)', 'the src row', 120)
      if (rowAt(element, 3)?.getAttribute('aria-expanded') !== 'false') {
        throw new Error('src is not collapsed')
      }
    })
    await step('an expand of src loads its children at level 2', async () => {
      await toggle(3)
      await until(() => label(4) === 'api (2)', 'the api row', 120)
      if (rowAt(element, 4)?.getAttribute('aria-level') !== '2') throw new Error('api level')
    })
    await step('an expand of api loads its children at level 3', async () => {
      await toggle(4)
      await until(() => cellText(element, 5, 'name') === 'v1', 'the v1 row', 120)
      if (rowAt(element, 5)?.getAttribute('aria-level') !== '3') throw new Error('v1 level')
    })
  },
}

export const template = <template>
  <Surface
    @title="Server tree"
    @caption="A folder loads its children from the server when it expands."
  >
    <FolderGrid
      @label={{story.props.label}}
      @delay={{story.props.delay}}
      @onRequest={{story.actions.onRequest}}
    />
  </Surface>
</template>
