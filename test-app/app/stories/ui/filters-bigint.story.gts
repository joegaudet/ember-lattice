// The BigInt filter in the filters panel: the number conditions, an exact compare past the safe
// integers, and no filter for text that is not an integer. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { SideBar } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import ListStyles from 'test-app/list/list-styles'
import { uiTable } from 'test-app/grid/table-of'
import { features } from 'test-app/ui/fixtures'
import { BIG, entryId, enumType, inFilter, ledgerRows, numberType } from './ledger.ts'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

const BigIntFilterDemo: TOC<{ Args: { label: string } }> = <template>
  <ListStyles />
  <Surface @caption="Serial holds values past 2^53. The filter compares them exactly.">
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
  name: 'Lattice/UI/Filters/BigInt',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Ledger' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const value = () =>
      query<HTMLInputElement>(element, inFilter('Serial', 'input[aria-label="Filter value"]'))
    const condition = () => query(element, inFilter('Serial', 'select[aria-label="Condition"]'))
    await step('a numeric text input, with the number conditions', async () => {
      await until(() => element.querySelector(inFilter('Serial', 'input')) !== null, 'the input')
      if (value().type !== 'text' || value().inputMode !== 'numeric') {
        throw new Error('the value input is not a numeric text input')
      }
      const ops = Array.from(element.querySelectorAll(inFilter('Serial', 'option'))).map(o =>
        o.getAttribute('value'),
      )
      const want = ['eq', 'ne', 'lt', 'lte', 'gt', 'gte', 'between', 'blank', 'notBlank']
      if (!same(ops.map(String), want)) throw new Error(`the conditions: ${ops.join(', ')}`)
    })
    await step('greater than 2^63 + 3 keeps e4 and e5: an exact compare', async () => {
      await fillIn(condition(), 'gt')
      await fillIn(value(), `${BIG + 3n}`)
      await until(() => same(rowIds(element), ['e4', 'e5']), 'the rows e4 and e5')
    })
    await step('1.5 is not an integer: the input is invalid and no filter applies', async () => {
      await fillIn(value(), '1.5')
      await until(() => value().getAttribute('aria-invalid') === 'true', 'aria-invalid')
      await until(() => rowIds(element).length === 6, 'all 6 rows')
    })
    await step('between 2^63 + 1 and 2^63 + 2 keeps e1 and e2', async () => {
      await fillIn(condition(), 'between')
      await fillIn(value(), `${BIG + 1n}`)
      await fillIn(
        query(element, inFilter('Serial', 'input[aria-label="Filter value to"]')),
        `${BIG + 2n}`,
      )
      await until(() => same(rowIds(element), ['e1', 'e2']), 'the rows e1 and e2')
    })
  },
}

export const template = <template><BigIntFilterDemo @label={{story.props.label}} /></template>
