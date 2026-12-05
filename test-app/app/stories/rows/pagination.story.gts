// LatticeGrid with the row pagination feature of the engine. The grid shows one page of rows;
// the Joinery buttons go to the previous and the next page. The story controls the
// `pagination` slice of the table state with `@state` and `@onStateChange`.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridState } from '@ember-lattice/ember'
import { createPaginatedRowModel, rowPaginationFeature } from '@ember-lattice/core'
import type { PaginationState } from '@ember-lattice/core'
import { Button } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import { manySales, saleId } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { cell, expect, text } from './dom.ts'

const pageFeatures = { rowPaginationFeature, paginatedRowModel: createPaginatedRowModel() }
const sales = manySales(1, 45)

class PagedSales extends Component<{ Args: { label: string } }> {
  @tracked pagination: PaginationState = { pageIndex: 0, pageSize: 10 }

  get state(): GridState {
    return { pagination: this.pagination }
  }

  onStateChange = (state: GridState) => {
    this.pagination = state['pagination'] as PaginationState
  }

  get pageCount() {
    return Math.ceil(sales.length / this.pagination.pageSize)
  }

  get page() {
    return `Page ${this.pagination.pageIndex + 1} of ${this.pageCount}`
  }

  get atFirst() {
    return this.pagination.pageIndex === 0
  }

  get atLast() {
    return this.pagination.pageIndex >= this.pageCount - 1
  }

  goTo = (pageIndex: number) => {
    this.pagination = { ...this.pagination, pageIndex }
  }
  previous = () => this.goTo(this.pagination.pageIndex - 1)
  next = () => this.goTo(this.pagination.pageIndex + 1)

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
      <LatticeGrid
        @data={{sales}}
        @getRowId={{saleId}}
        @features={{pageFeatures}}
        @state={{this.state}}
        @onStateChange={{this.onStateChange}}
        @label={{@label}}
        @rowHeight={{32}}
        as |g|
      >
        <g.Column @id="city" @label="City" @size={{140}} />
        <g.Column @id="amount" @label="Amount" @size={{100}} />
      </LatticeGrid>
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
