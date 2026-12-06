// Floating filters: a filter row under the headers. A short condition such as `>= 150` in a
// cell of the row writes the column filter. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridFloatingFilter } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

const FloatingFiltersDemo: TOC<{ Args: { label: string; rows: number } }> = <template>
  <Surface @caption="Type a condition such as >= 150 in the filter row under the headers.">
    <div style="block-size: 400px">
      <LatticeGrid
        @data={{orderRows @rows}}
        @getRowId={{orderId}}
        @features={{features}}
        @tableOptions={{orderOptions}}
        @floatingFilter={{GridFloatingFilter}}
        @label={{@label}}
        @rowHeight={{32}}
        as |g|
      >
        <g.ColumnGroup @id="who" @label="Who" as |who|>
          <who.Column @id="customer" @label="Customer" @filterFn="node" @filter="text" />
          <who.Column @id="city" @label="City" @filterFn="node" @filter="set" />
        </g.ColumnGroup>
        <g.Column @id="amount" @label="Amount" @filterFn="node" @filter="number" @sortFn="basic" />
        <g.Column @id="placed" @label="Placed" @filterFn="node" @filter="date" />
        <g.Column @id="sku" @label="SKU" @filterFn="node" @filter="set" />
      </LatticeGrid>
    </div>
  </Surface>
</template>

export const story = {
  name: 'Lattice/UI/Floating filters',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    rows: { type: 'number', label: 'Rows', defaultValue: 20, min: 20, max: 1000, step: 10 },
  }),
  play: async ({ element, step }: PlayContext) => {
    const input = query(element, '.lt-floating-row [data-column-id="amount"] input')
    await step('the filter cell is not a tab stop, and has a name', () => {
      if (input.getAttribute('tabindex') !== '-1') throw new Error('the input is a tab stop')
      const name = input.getAttribute('aria-label')
      if (name !== 'Filter Amount') throw new Error(`the input name is ${name}`)
    })
    await step('">= 150" keeps the amounts of 150 and more', async () => {
      await fillIn(input, '>= 150')
      await until(
        () => same(rowIds(element).slice(0, 5), ['o15', 'o16', 'o17', 'o18', 'o19']),
        'the rows o15 to o19',
      )
      await until(
        () => element.querySelector('.lt-live [data-live="count"]')?.textContent?.trim() !== '',
        'the live count',
      )
    })
  },
}

export const template = <template>
  <FloatingFiltersDemo @label={{story.props.label}} @rows={{story.props.rows}} />
</template>
