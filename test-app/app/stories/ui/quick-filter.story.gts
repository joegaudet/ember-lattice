// The quick filter: a search input that writes the global filter after a short wait. It keeps
// the advanced filter of the table (amount < 200). Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { QuickFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

class QuickFilterDemo extends Component<{ Args: { label: string; debounce: number } }> {
  // The advanced filter goes in the initial state: a write in the render is not permitted.
  table = makeOrders(40, {
    globalFilter: { advanced: { column: 'amount', op: 'lt', value: 200 } },
  })

  <template>
    <Surface @caption="Search all columns. An advanced filter (Amount < 200) also applies.">
      <QuickFilter @table={{this.table}} @debounce={{@debounce}} />
      <div style="block-size: 400px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
      </div>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/UI/Quick filter',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    debounce: {
      type: 'number',
      label: 'Debounce (ms)',
      defaultValue: 100,
      min: 0,
      max: 1000,
      step: 50,
    },
  }),
  play: async ({ element, step }: PlayContext) => {
    const input = query(element, 'input[type="search"]')
    await step('the input has a name', () => {
      const name = input.getAttribute('aria-label')
      if (name !== 'Search all columns') throw new Error(`the input name is ${name}`)
    })
    await step('"ada" keeps the rows of Ada with an amount under 200', async () => {
      await fillIn(input, 'ada')
      await until(() => same(rowIds(element), ['o0', 'o5', 'o10', 'o15']), 'the rows of Ada')
    })
  },
}

export const template = <template>
  <QuickFilterDemo @label={{story.props.label}} @debounce={{story.props.debounce}} />
</template>
