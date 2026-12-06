// The engine form, on purpose: `pivotView` makes a second table with generated pivot columns,
// and `ColumnsPanel` beside the grid writes the pivot state of the source table. The template form
// has no declaration for generated columns (ADR 0028).
// "Show values as": the "Show as" select on a Values chip shows a pivot value as a part of a
// total. The grid with `pivotView` shows the new values. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { ColumnsPanel, pivotView } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, fillIn, keyOn, query, until } from '../play.ts'
import { makePivotOrders } from 'test-app/ui/fixtures'
import { same, texts, untilShow } from './helpers.ts'
import Surface from '../surface.gts'

class ShowValuesAsDemo extends Component<{ Args: { label: string } }> {
  table = makePivotOrders(8)

  <template>
    <Surface @caption="Pick a mode in the Show as select of the Amount chip, in the Values zone.">
      <div style="display: grid; grid-template-columns: 280px 1fr; gap: 12px">
        <ColumnsPanel @table={{this.table}} />
        <div style="block-size: 400px; display: grid">
          <LatticeGrid @table={{pivotView this.table}} @label={{@label}} @rowHeight={{32}} />
        </div>
      </div>
    </Surface>
  </template>
}

const item = (id: string) => `[role="treeitem"][data-column-id="${id}"]`
const showAs = '[data-zone="values"] select[aria-label="Show Amount as"]'
const ada = (root: HTMLElement) =>
  texts(root, `.lt-body .lt-row [data-column-id="${CSS.escape('["Ada","sum(amount)"]')}"]`)

export const story = {
  name: 'Lattice/UI/Show values as',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a pivot of the Amount sums: cities by customer', async () => {
      query(element, item('city')).focus()
      await keyOn(query(element, item('city')), 'G', { altKey: true })
      await keyOn(query(element, item('amount')), 'V', { altKey: true })
      await keyOn(query(element, item('customer')), 'P', { altKey: true })
      await click(query(element, '[role="checkbox"][aria-label="Pivot mode"]'))
      await untilShow(
        () => ada(element).slice(0, 3).join() === ',0,50',
        () => `the Ada sums (${ada(element).join(', ')})`,
      )
    })
    await step('the Show as select lists the modes', () => {
      const want = ['No calculation', '% of grand total', '% of row total', '% of column total']
      const got = texts(element, `${showAs} option`)
      if (!same(got, want)) throw new Error(`the modes: ${got.join(', ')}`)
    })
    await step('"% of column total" changes the values in the grid', async () => {
      await fillIn(query(element, showAs), 'percentOfColumnTotal')
      await untilShow(
        () => ada(element).slice(0, 3).join() === ',0,1',
        () => `the Ada parts (${ada(element).join(', ')})`,
      )
    })
    await step('"No calculation" shows the sums again', async () => {
      await fillIn(query(element, showAs), '')
      await until(() => ada(element).slice(0, 3).join() === ',0,50', 'the Ada sums')
    })
  },
}

export const template = <template><ShowValuesAsDemo @label={{story.props.label}} /></template>
