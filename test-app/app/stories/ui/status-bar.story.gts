// The status bar under a grid: the total, filtered and selected row counts, and a block for
// more content. The table starts with a filter on Customer and two selected rows.
import Component from '@glimmer/component'
import { Badge } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridFloatingFilter, StatusBar } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import Surface from '../surface.gts'

class StatusBarDemo extends Component<{ Args: { label: string; note: string } }> {
  table = makeOrders(20, {
    columnFilters: [{ id: 'customer', value: { column: 'customer', op: 'eq', value: 'Ada' } }],
    rowSelection: { o0: true, o5: true },
  })

  <template>
    <Surface @caption="The status bar counts the rows. Change a filter in the filter row.">
      <div style="block-size: 320px">
        <LatticeGrid
          @table={{this.table}}
          @label={{@label}}
          @rowHeight={{32}}
          @floatingFilter={{GridFloatingFilter}}
        />
      </div>
      <StatusBar @table={{this.table}}><Badge @variant="secondary">{{@note}}</Badge></StatusBar>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/UI/Status bar',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    note: { type: 'string', label: 'Slot text', defaultValue: 'Live data' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const stat = (name: string) =>
      element.querySelector(`[data-stat="${name}"]`)?.textContent?.trim()
    await step('it counts the total, filtered and selected rows', async () => {
      await until(
        () =>
          stat('total') === 'Total: 20' &&
          stat('filtered') === 'Filtered: 4' &&
          stat('selected') === 'Selected: 2',
        'the three counts',
      )
    })
    await step('a new filter changes the filtered count', async () => {
      await fillIn(query(element, '.lt-floating-row [data-column-id="amount"] input'), '>= 100')
      await until(() => stat('filtered') === 'Filtered: 2', 'Filtered: 2')
    })
    await step('the block shows the slot content', () => {
      query(element, '.lt-status-bar [data-slot="badge"]')
    })
  },
}

export const template = <template>
  <StatusBarDemo @label={{story.props.label}} @note={{story.props.note}} />
</template>
