// LatticeGrid: master and detail. The toggle in a row opens a detail row under it. The detail
// row has its measured height. With "Nested grid", the detail is a second grid with its own keys.
import Component from '@glimmer/component'
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, keyOn, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { cell, expect, row, text } from './dom.ts'

const Detail: TOC<{ Args: { row: GridRow } }> = <template>
  <div class="detail" style="block-size: 120px; padding: 0.5rem; color: var(--muted-foreground)">
    Detail of
    {{@row.id}}
  </div>
</template>

const orders = demoRows(10)
const lines = demoRows(3)
const columns = demoColumns(2)

const NestedDetail: TOC<{ Args: { row: GridRow } }> = <template>
  <div class="detail" style="block-size: 160px; padding: 0.5rem">
    <LatticeGrid
      @data={{lines}}
      @getRowId={{demoRowId}}
      @label="Lines of {{@row.id}}"
      @rowHeight={{32}}
      as |g|
    >
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </div>
</template>

class Orders extends Component<{ Args: { label: string; nested: boolean } }> {
  get detail() {
    return this.args.nested ? NestedDetail : Detail
  }
  <template>
    <LatticeGrid
      @data={{orders}}
      @getRowId={{demoRowId}}
      @label={{@label}}
      @rowHeight={{32}}
      @detailRow={{this.detail}}
      as |g|
    >
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </template>
}

export const story = {
  name: 'Lattice/Grid/Rows/Master detail',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    nested: { type: 'boolean', label: 'Nested grid', defaultValue: true },
  }),
  play: async ({ element, step }: PlayContext) => {
    const grid = query(element, '.lt-grid')
    const toggle = () => query(element, `${cell(3, 1)} .lt-detail-toggle`)
    await step('the toggle opens a detail row under row r1', async () => {
      expect(toggle().getAttribute('aria-expanded') === 'false', 'the detail is closed')
      await click(toggle())
      await until(() => grid.getAttribute('aria-rowcount') === '12', 'one more row')
      expect(toggle().getAttribute('aria-expanded') === 'true', 'the toggle is open')
      expect(query(element, row(4)).classList.contains('lt-detail-row'), 'a detail row')
      expect(text(element, cell(5, 1)) === '2', 'the next row follows the detail row')
      // The test page has a scale: compare the gap with the scale of the scroller.
      const scroller = query(element, '.lt-scroller')
      const scale = () => scroller.getBoundingClientRect().height / scroller.offsetHeight
      const top = (aria: number) => query(element, row(aria)).getBoundingClientRect().top
      await until(
        () => (top(5) - top(4)) / scale() >= 120,
        'the detail row has its measured height',
      )
    })
    if (story.props.nested) {
      await step('the nested grid moves its own active cell', async () => {
        const inner = (r: number, c: number) => cell(r, c, 'Lines of r1')
        await until(() => element.querySelector(inner(2, 1)) !== null, 'the nested grid')
        expect(element.querySelectorAll('[role="grid"], [role="treegrid"]').length === 2, 'grids')
        const first = query(element, inner(2, 1))
        first.focus()
        await keyOn(first, 'ArrowDown')
        await until(() => document.activeElement === query(element, inner(3, 1)), 'inner focus')
        expect(
          query(element, cell(3, 1)).getAttribute('tabindex') === '0',
          'the outer active cell stays',
        )
      })
    }
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Master detail"
    @caption="Open the details of a row. The detail row can hold any component, also a grid."
  >
    <Orders @label={{story.props.label}} @nested={{story.props.nested}} />
  </Surface>
</template>
