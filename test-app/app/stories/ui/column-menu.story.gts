// The column menu in each header: sort, pin, group by, hide and "Filter…". Enter or a click on
// the menu button opens it. Each render gets a new table.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridColumnMenu } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, fillIn, keyOn, press, query, until } from '../play.ts'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { menuItem, noPopup, rowIds, same, texts } from './helpers.ts'
import Surface from '../surface.gts'

const rows = orderRows(10)

const ColumnMenuDemo: TOC<{ Args: { label: string } }> = <template>
  <Surface @caption="Each header has a column menu. Press F2 on a header to reach it.">
    <div style="block-size: 400px">
      <LatticeGrid
        @data={{rows}}
        @getRowId={{orderId}}
        @features={{features}}
        @tableOptions={{orderOptions}}
        @label={{@label}}
        @rowHeight={{32}}
        as |g|
      >
        <g.ColumnGroup @id="who" @label="Who" as |who|>
          <who.Column
            @id="customer"
            @label="Customer"
            @filterFn="node"
            @filter="text"
            @sortable={{true}}
            @headerEnd={{GridColumnMenu}}
          />
          <who.Column
            @id="city"
            @label="City"
            @filterFn="node"
            @filter="set"
            @sortable={{true}}
            @headerEnd={{GridColumnMenu}}
          />
        </g.ColumnGroup>
        <g.Column
          @id="amount"
          @label="Amount"
          @filterFn="node"
          @filter="number"
          @sortFn="basic"
          @sortable={{true}}
          @headerEnd={{GridColumnMenu}}
        />
        <g.Column
          @id="placed"
          @label="Placed"
          @filterFn="node"
          @filter="date"
          @sortable={{true}}
          @headerEnd={{GridColumnMenu}}
        />
        <g.Column
          @id="sku"
          @label="SKU"
          @filterFn="node"
          @filter="set"
          @sortable={{true}}
          @headerEnd={{GridColumnMenu}}
        />
      </LatticeGrid>
    </div>
  </Surface>
</template>

const header = '.lt-header-cell[data-column-id="amount"]'
const trigger = `${header} .lt-header-slot button[aria-label="Amount column menu"]`

export const story = {
  name: 'Lattice/UI/Column menu',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const choose = async (label: string) => {
      await keyOn(query(element, trigger), 'Enter')
      await until(() => menuItem(label) !== undefined, `the menu item ${label}`)
      await click(menuItem(label)!)
    }
    await step('the menu lists the column actions', async () => {
      await keyOn(query(element, trigger), 'Enter')
      await until(() => document.querySelector('[role="menu"]') !== null, 'the menu')
      const want = ['Sort ascending', 'Sort descending', 'Clear sort', 'Pin to start']
      const got = texts(document, '[role^="menuitem"]')
      if (!same(got.slice(0, 4), want)) throw new Error(`the menu items: ${got.join(', ')}`)
      await press('Escape')
      await until(noPopup, 'the menu closes')
    })
    await step('"Sort descending" sorts the column', async () => {
      await choose('Sort descending')
      await until(noPopup, 'the menu closes')
      await until(
        () => query(element, header).getAttribute('aria-sort') === 'descending',
        'the descending sort',
      )
    })
    await step('"Filter…" opens the number filter in a popover', async () => {
      await choose('Filter…')
      const input = '[role="dialog"] input[aria-label="Filter value"]'
      await until(() => document.querySelector(input) !== null, 'the filter popover')
      await fillIn(document.querySelector(input)!, '30')
      await until(() => same(rowIds(element), ['o3']), 'the row o3')
    })
    await step('Escape closes the popover, and the filter stays', async () => {
      await press('Escape')
      await until(noPopup, 'the popover closes')
      await until(() => same(rowIds(element), ['o3']), 'the row o3')
    })
  },
}

export const template = <template><ColumnMenuDemo @label={{story.props.label}} /></template>
