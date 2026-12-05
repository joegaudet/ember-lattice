// The engine form, on purpose: `pivotView` makes a second table with generated pivot columns,
// and `ColumnsPanel` beside the grid writes the pivot state of the source table. The template form
// has no declaration for generated columns (ADR 0028).
// Pivot: the Row groups, Values and Column labels zones of the columns panel write the pivot
// state. `pivotView` gives the grid the pivot result. Alt+G, Alt+V and Alt+P on a column add it
// to a zone. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { ColumnsPanel, pivotView } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, keyOn, query, until } from '../play.ts'
import { makePivotOrders } from 'test-app/ui/fixtures'
import { texts, untilShow } from './helpers.ts'
import Surface from '../surface.gts'

class PivotDemo extends Component<{ Args: { label: string } }> {
  table = makePivotOrders(8)

  <template>
    <Surface
      @caption="Alt+G, Alt+V and Alt+P on a column add it to the Row groups, Values and Column labels zones."
    >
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
const headers = (root: HTMLElement) => texts(root, '.lt-header-cell')
const columnText = (root: HTMLElement, id: string) =>
  texts(root, `.lt-body .lt-row [data-column-id="${CSS.escape(id)}"]`)

export const story = {
  name: 'Lattice/UI/Pivot',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('pivot mode off: the grid shows the source columns', async () => {
      await until(() => headers(element).includes('SKU'), 'the SKU header')
    })
    await step('City to Row groups, Amount to Values, Customer to Column labels', async () => {
      query(element, item('city')).focus()
      await keyOn(query(element, item('city')), 'G', { altKey: true })
      await keyOn(query(element, item('amount')), 'V', { altKey: true })
      await keyOn(query(element, item('customer')), 'P', { altKey: true })
      const zone = (name: string) => query(element, `[data-zone="${name}"]`).textContent ?? ''
      await until(
        () =>
          zone('group').includes('City') &&
          zone('values').includes('Amount') &&
          zone('pivot').includes('Customer'),
        'the three zones',
      )
    })
    await step('pivot mode on: a column for each customer, a row for each city', async () => {
      await click(query(element, '[role="checkbox"][aria-label="Pivot mode"]'))
      await untilShow(
        () =>
          !headers(element).includes('SKU') &&
          ['City', 'Ada', 'Eve', 'sum(amount)'].every(h => headers(element).includes(h)),
        () => `the pivot headers (${headers(element).join(', ')})`,
      )
      await untilShow(
        () => columnText(element, 'city').slice(0, 3).join() === 'Lima,Oslo,Paris',
        () => `the cities (${columnText(element, 'city').join(', ')})`,
      )
      const ada = columnText(element, '["Ada","sum(amount)"]')
      if (ada.slice(0, 3).join() !== ',0,50') throw new Error(`the Ada sums: ${ada.join(', ')}`)
    })
  },
}

export const template = <template><PivotDemo @label={{story.props.label}} /></template>
