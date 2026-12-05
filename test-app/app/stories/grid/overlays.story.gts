// Overlays: the grid shows "Loading…" while `@loading` is true, and "No rows" when the table
// has no rows. The message is a status outside `role="grid"`. The State control picks the state.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, tick, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expectEqual } from './helpers.ts'

const full = demoRows(20)
const empty = demoRows(0)
const columns = demoColumns(3)

type OverlayState = 'rows' | 'loading' | 'empty'

const message = (root: HTMLElement) =>
  root.querySelector('.lt-grid-root > .lt-overlay-message')?.textContent?.trim() ?? ''
const busy = (root: HTMLElement) => query(root, '.lt-grid').getAttribute('aria-busy')

const isState = (state: unknown, value: OverlayState) => state === value

export const story = {
  name: 'Lattice/Grid/Overlays',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    state: {
      type: 'select',
      label: 'State',
      defaultValue: 'loading',
      options: ['rows', 'loading', 'empty'],
    },
  }),
  play: async ({ element, step }: PlayContext) => {
    try {
      await step('the loading state shows "Loading…" and marks the grid busy', async () => {
        story.props.state = 'loading'
        await until(() => message(element) === 'Loading…', 'the loading message')
        expectEqual(busy(element), 'true', 'aria-busy')
        const status = query(element, '.lt-grid-root > .lt-overlay-message')
        expectEqual(status.getAttribute('role'), 'status', 'a status')
      })
      await step('the empty state shows "No rows" outside the grid', async () => {
        story.props.state = 'empty'
        await until(() => message(element) === 'No rows', 'the no rows message')
        expectEqual(element.querySelector('[role="grid"] .lt-overlay-message'), null, 'outside')
      })
      await step('the rows state shows no overlay', async () => {
        story.props.state = 'rows'
        await until(() => message(element) === '' && busy(element) === null, 'no overlay')
      })
    } finally {
      story.props.state = 'loading'
      await tick()
    }
  },
}

export const template = <template>
  <Surface @height="360px" @caption="Pick a state in the controls: rows, loading or no rows.">
    <LatticeGrid
      @data={{if (isState story.props.state "empty") empty full}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      @loading={{isState story.props.state "loading"}}
      as |g|
    >
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
