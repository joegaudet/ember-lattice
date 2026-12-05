// LatticeGrid: the row number column. It shows the display position of each row and is pinned
// at the inline start. A sort changes the rows, not the numbers. `<g.RowNumberColumn />` declares
// it.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { cell, expect, text } from './dom.ts'

const rows = demoRows(100)
const columns = demoColumns(3)

const NumberedRows: TOC<{ Args: { label: string } }> = <template>
  <LatticeGrid @data={{rows}} @getRowId={{demoRowId}} @label={{@label}} @rowHeight={{32}} as |g|>
    <g.RowNumberColumn />
    {{#each columns as |c|}}
      <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} @sortable={{true}} />
    {{/each}}
  </LatticeGrid>
</template>

export const story = {
  name: 'Lattice/Grid/Rows/Row numbers',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the row number column is pinned and counts from 1', async () => {
      const head = query(element, '.lt-header-cell[aria-colindex="1"]')
      expect(head.textContent?.trim() === 'Row', 'the header is Row')
      expect(head.dataset['pinned'] === 'start', 'the column is pinned at the start')
      expect(text(element, cell(2, 1)) === '1' && text(element, cell(3, 1)) === '2', 'numbers')
    })
    await step('a descending sort changes the rows, not the numbers', async () => {
      const header = query(element, '.lt-header-cell[data-column-id="c0"]')
      for (let i = 0; i < 2 && header.getAttribute('aria-sort') !== 'descending'; i++) {
        await click(header)
      }
      await until(() => text(element, cell(2, 2)) === '99', 'the rows sorted descending')
      expect(text(element, cell(2, 1)) === '1', 'the first row is still number 1')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Row numbers"
    @caption="The first column shows the position of each row. Sort a column: the numbers stay."
  >
    <NumberedRows @label={{story.props.label}} />
  </Surface>
</template>
