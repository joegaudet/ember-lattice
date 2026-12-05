// LatticeGrid: a full-width row. Row r2 is a banner: one cell across all the columns. The arrow
// keys go into the banner cell and out of it.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { Badge } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { cell, expect, row } from './dom.ts'

const Banner: TOC<{ Args: { row: GridRow } }> = <template>
  <span class="banner" style="display: flex; align-items: center; gap: 0.5rem">
    <Badge @variant="secondary">Banner</Badge>
    <span>Section after {{@row.id}}</span>
  </span>
</template>

const isBanner = (r: GridRow) => r.id === 'r2'

const rows = demoRows(10)
const columns = demoColumns(3)

const BannerGrid: TOC<{ Args: { label: string } }> = <template>
  <LatticeGrid
    @data={{rows}}
    @getRowId={{demoRowId}}
    @label={{@label}}
    @rowHeight={{32}}
    @isFullWidthRow={{isBanner}}
    @fullWidthRow={{Banner}}
    as |g|
  >
    {{#each columns as |c|}}
      <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
    {{/each}}
  </LatticeGrid>
</template>

export const story = {
  name: 'Lattice/Grid/Rows/Full-width rows',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const banner = `${row(4)} > [role="gridcell"]`
    await step('the banner row has one cell across the three columns', async () => {
      await until(() => element.querySelector(banner) !== null, 'the banner row')
      expect(element.querySelectorAll(banner).length === 1, 'one cell')
      const only = query(element, banner)
      expect(only.getAttribute('aria-colspan') === '3', 'the cell spans three columns')
      expect(only.querySelector('.banner') !== null, 'the banner component renders')
    })
    await step('ArrowDown goes into the banner and out of it', async () => {
      const above = query(element, cell(3, 2))
      above.focus()
      await keyOn(above, 'ArrowDown')
      await until(() => document.activeElement === query(element, banner), 'the banner focus')
      await keyOn(query(element, banner), 'ArrowDown')
      await until(() => document.activeElement === query(element, cell(5, 1)), 'the next row')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Full-width rows"
    @caption="A full-width row is one cell across all the columns, for a banner or a section."
  >
    <BannerGrid @label={{story.props.label}} />
  </Surface>
</template>
