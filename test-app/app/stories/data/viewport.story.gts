// The viewport row model: the grid tells the source which rows are in view, and the source
// sends those rows and pushes their changes. A pushed change updates the row in place.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { ViewportRowModel, arrayDataSource } from '@ember-lattice/data'
import { Button } from '@ember-joinery/ember'
import { on } from '@ember/modifier'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import Surface from '../surface.gts'
import { cellText, rowAt, scrollTop } from './fixtures.ts'
import { makeServerTable, people, peopleAllowList } from 'test-app/data/fixtures'

const ROW_H = 32

interface Args {
  label: string
  live: boolean
}

class LiveGrid extends Component<{ Args: Args }> {
  inner = arrayDataSource(people(1000), peopleAllowList)
  table = makeServerTable()
  model = new ViewportRowModel({ source: this.inner, table: this.table })
  updates = 0
  // A native timer, not an Ember timer: the story tests do not wait for it.
  timer = setInterval(() => {
    if (this.args.live) this.push()
  }, 250)

  /** Pushes a new name and salary for one of the first ten rows. */
  push = () => {
    const id = 1 + (this.updates % 10)
    this.updates++
    this.inner.push({
      v: 1,
      update: [{ id, name: `Live ${this.updates}`, team: 'red', salary: 2000 + this.updates }],
    })
  }

  willDestroy() {
    super.willDestroy()
    clearInterval(this.timer)
    this.model.disconnect()
  }

  <template>
    <Surface
      @title="Viewport row model"
      @caption="The source sends only the rows in view, and pushes their changes."
    >
      <:toolbar>
        <Button @variant="outline" @size="sm" data-push {{on "click" this.push}}>
          Push an update
        </Button>
      </:toolbar>
      <:default>
        <div style="block-size: 400px">
          <LatticeGrid
            @table={{this.table}}
            @rowModel={{this.model}}
            @label={{@label}}
            @rowHeight={{ROW_H}}
          />
        </div>
      </:default>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Data/Viewport',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'People' },
    live: { type: 'boolean', label: 'Live updates (4 a second)', defaultValue: false },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the source sends the rows in view', async () => {
      await until(() => cellText(element, 2, 'name') === 'Person 0', 'Person 0', 300)
    })
    await step('a pushed change updates the row in place', async () => {
      const row = rowAt(element, 3)
      await click(query(element, '[data-push]'))
      await until(() => cellText(element, 3, 'name') === 'Live 1', 'Live 1')
      if (rowAt(element, 3) !== row) throw new Error('the row element changed')
    })
    await step('a scroll asks for the new rows in view', async () => {
      await scrollTop(query(element, '.lt-scroller'), 500 * ROW_H)
      await until(() => cellText(element, 502, 'name') === 'Person 500', 'Person 500', 300)
    })
  },
}

export const template = <template>
  <LiveGrid @label={{story.props.label}} @live={{story.props.live}} />
</template>
