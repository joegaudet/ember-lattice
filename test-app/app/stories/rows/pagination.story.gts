// LatticeGrid with the row pagination feature of the engine. The grid shows one page of rows;
// the Joinery buttons go to the previous and the next page.
import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { LatticeGrid } from '@ember-lattice/ember'
import {
  columnSizingFeature,
  constructTable,
  createPaginatedRowModel,
  emberReactivityBindings,
  rowPaginationFeature,
  tableFeatures,
} from '@ember-lattice/core'
import { Button } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import { manySales } from 'test-app/grid/row-fixtures'
import type { Sale } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { cell, expect, text } from './dom.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  rowPaginationFeature,
  paginatedRowModel: createPaginatedRowModel(),
})

class PagedSales extends Component<{ Args: { label: string } }> {
  table = constructTable({
    features,
    columns: [
      { id: 'city', accessorKey: 'city', header: 'City', size: 140 },
      { id: 'amount', accessorKey: 'amount', header: 'Amount', size: 100 },
    ],
    data: manySales(1, 45),
    getRowId: (row: Sale) => row.id,
    initialState: { pagination: { pageIndex: 0, pageSize: 10 } },
  })

  get page() {
    return `Page ${this.table.store.state.pagination.pageIndex + 1} of ${this.table.getPageCount()}`
  }
  get atFirst() {
    return this.table.store.state.pagination.pageIndex === 0
  }
  get atLast() {
    return this.table.store.state.pagination.pageIndex >= this.table.getPageCount() - 1
  }
  previous = () => this.table.previousPage()
  next = () => this.table.nextPage()

  <template>
    <div style="display: grid; grid-template-rows: auto 1fr; block-size: 100%">
      <div
        style="display: flex; align-items: center; gap: 0.5rem; padding: 0.5rem; border-block-end: 1px solid var(--border)"
      >
        <Button
          @variant="outline"
          @size="sm"
          class="previous-page"
          disabled={{this.atFirst}}
          {{on "click" this.previous}}
        >Previous</Button>
        <Button
          @variant="outline"
          @size="sm"
          class="next-page"
          disabled={{this.atLast}}
          {{on "click" this.next}}
        >Next</Button>
        <span class="page" style="font-size: 0.8125rem; color: var(--muted-foreground)">
          {{this.page}}
        </span>
      </div>
      <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
    </div>
  </template>
}

export const story = {
  name: 'Lattice/Grid/Rows/Pagination',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Sales' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const grid = query(element, '.lt-grid')
    await step('the grid shows the first page of 10 rows', async () => {
      await until(() => text(element, cell(2, 1)) === 'City 0', 'the first row')
      expect(grid.getAttribute('aria-rowcount') === '11', 'ten rows and the header row')
      expect(text(element, '.page') === 'Page 1 of 5', 'the page text')
    })
    await step('Next shows the second page', async () => {
      await click(query(element, '.next-page'))
      await until(() => text(element, cell(2, 1)) === 'City 10', 'the second page')
      expect(text(element, '.page') === 'Page 2 of 5', 'the page text')
      // Previous is now on. Its fade from the off look ends before the audit.
      const previous = query<HTMLButtonElement>(element, '.previous-page')
      expect(!previous.disabled, 'Previous is on')
      await until(() => getComputedStyle(previous).opacity === '1', 'the end of the fade')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Pagination"
    @caption="The engine pages the rows. The grid shows only the rows of the current page."
  >
    <PagedSales @label={{story.props.label}} />
  </Surface>
</template>
