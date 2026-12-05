// Typed filters: `@type` gives the filter its defaults (`meta.columnType`). The type gives the
// condition list and the parse of the input (`2,500` reads as 2500), and an enum type gets the
// set filter with the type labels. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { SideBar } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import ListStyles from 'test-app/list/list-styles'
import { uiTable } from 'test-app/grid/table-of'
import { features } from 'test-app/ui/fixtures'
import { entryId, enumType, inFilter, ledgerRows, numberType } from './ledger.ts'
import { rowIds, same, texts, untilShow } from './helpers.ts'
import Surface from '../surface.gts'

const TypedFilterDemo: TOC<{ Args: { label: string } }> = <template>
  <ListStyles />
  <Surface @caption="The column types of Qty and Status set the filter conditions and inputs.">
    <div style="block-size: 420px">
      <LatticeGrid
        @data={{ledgerRows}}
        @getRowId={{entryId}}
        @features={{features}}
        @label={{@label}}
        @rowHeight={{32}}
      >
        <:columns as |g|>
          <g.Column @id="serial" @label="Serial" @filterFn="node" @filter="bigint" />
          <g.Column @id="qty" @label="Qty" @filterFn="node" @type={{numberType}} />
          <g.Column @id="status" @label="Status" @filterFn="node" @type={{enumType}} />
        </:columns>
        <:sideBar as |grid|>
          <SideBar @table={{uiTable grid.table}} @defaultPanel="filters" />
        </:sideBar>
      </LatticeGrid>
    </div>
  </Surface>
</template>

export const story = {
  name: 'Lattice/UI/Filters/Typed',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Ledger' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const value = () =>
      query<HTMLInputElement>(element, inFilter('Qty', 'input[aria-label="Filter value"]'))
    await step('the number type gives its conditions and a text input', async () => {
      const want = ['Greater than', 'Less than', 'Between', 'Blank']
      await untilShow(
        () => same(texts(element, inFilter('Qty', 'option')), want),
        () => `the conditions (${texts(element, inFilter('Qty', 'option')).join(', ')})`,
      )
      if (value().type !== 'text') throw new Error(`the input type is ${value().type}`)
    })
    await step('"2,500" parses as 2500 and keeps e3 to e5', async () => {
      await fillIn(value(), '2,500')
      await until(() => same(rowIds(element), ['e3', 'e4', 'e5']), 'the rows e3 to e5')
    })
    await step('text that does not parse removes the filter', async () => {
      await fillIn(value(), 'lots')
      await until(() => rowIds(element).length === 6, 'all 6 rows')
    })
    await step('the enum type gets the set filter, with the type labels', async () => {
      const labels = () => texts(element, inFilter('Status', '.lt-set-filter-value'))
      await untilShow(
        () => same(labels(), ['On hold', 'Open']),
        () => `the labels (${labels().join(', ')})`,
      )
    })
  },
}

export const template = <template><TypedFilterDemo @label={{story.props.label}} /></template>
