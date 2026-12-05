// Cell range selection: Shift+arrow keys extend a range from the active cell, Shift+click
// extends it to the clicked cell, and Ctrl+click adds a second range. The cells in a range have
// `aria-selected="true"`, and `rangeSummary` gives the count, the sum and the average. The
// status bar block gets the table of the grid. Each render makes a new grid.
import { LatticeGrid } from '@ember-lattice/ember'
import { Badge } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, query, tick, until } from '../play.ts'
import { codeOf, itemId, items, keepRanges, rangeFeatures } from 'test-app/editing/fixtures'
import { rangeSummaryOf } from 'test-app/grid/table-of'
import Surface from '../surface.gts'
import { expectEqual } from './helpers.ts'

const rows = items(6)

const cell = (root: HTMLElement, row: number, column: string) =>
  query(root, `.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)
const selected = (root: HTMLElement) =>
  Array.from(root.querySelectorAll('.lt-body [role="gridcell"][aria-selected="true"]'))
    .map(c => {
      const row = Number(c.closest('[role="row"]')?.getAttribute('aria-rowindex')) - 2
      return `${row}:${c.getAttribute('data-column-id') ?? ''}`
    })
    .join(' ')
const summary = (root: HTMLElement) =>
  query(root, '[data-test-summary]').textContent?.replace(/\s+/g, ' ').trim()

async function press(el: Element, init: MouseEventInit = {}) {
  el.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, cancelable: true, ...init }))
  el.dispatchEvent(new MouseEvent('mouseup', { bubbles: true, cancelable: true, ...init }))
  await tick()
}

export const story = {
  name: 'Lattice/Grid/Selection/Range',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('Shift+ArrowDown twice selects three quantities', async () => {
      const qty = cell(element, 0, 'qty')
      qty.focus()
      await keyOn(qty, 'ArrowDown', { shiftKey: true })
      await keyOn(qty, 'ArrowDown', { shiftKey: true })
      await until(() => selected(element) === '0:qty 1:qty 2:qty', 'three cells')
      expectEqual(summary(element), '3 cells, sum 60, average 20', 'the summary')
      expectEqual(document.activeElement, qty, 'the active cell stays')
    })
    await step('Shift+click extends the range to a block', async () => {
      await press(cell(element, 0, 'name'))
      await press(cell(element, 1, 'qty'), { shiftKey: true })
      await until(() => selected(element) === '0:name 0:qty 1:name 1:qty', 'a block of four cells')
    })
    await step('Ctrl+click adds a second range', async () => {
      await press(cell(element, 3, 'done'), { ctrlKey: true })
      await until(() => selected(element) === '0:name 0:qty 1:name 1:qty 3:done', 'a second range')
    })
  },
}

export const template = <template>
  <Surface
    @caption="Shift+arrow keys or Shift+click extend the range. Ctrl+click adds a range."
    @height="280px"
  >
    <LatticeGrid
      @data={{rows}}
      @getRowId={{itemId}}
      @features={{rangeFeatures}}
      @tableOptions={{keepRanges}}
      @label={{story.props.label}}
      @rowHeight={{32}}
    >
      <:columns as |g|>
        <g.Column @id="name" @label="Name" />
        <g.Column @id="qty" @label="Qty" @align="end" />
        <g.Column @id="due" @label="Due" />
        <g.Column @id="status" @label="Status" />
        <g.Column @id="done" @label="Done" />
        <g.Column @id="code" @label="Code" @value={{codeOf}} />
      </:columns>
      <:statusBar as |grid|>
        {{#let (rangeSummaryOf grid.table) as |sum|}}
          <Badge @variant="secondary" data-test-summary>
            {{sum.count}}
            cells, sum
            {{sum.sum}}, average
            {{sum.average}}
          </Badge>
        {{/let}}
      </:statusBar>
    </LatticeGrid>
  </Surface>
</template>
