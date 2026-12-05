// The columns of `makeOrders` in the template form (ADR 0028), for the tests of
// `@ember-lattice/ui`. Put `<OrderColumns>` in the block of a `LatticeGrid` with
// `@data={{orderRows n}}`, `@getRowId={{orderId}}`, `@features={{features}}` and
// `@tableOptions={{orderOptions}}`. It declares the Who group (Customer, City), Amount, Placed and
// SKU, each with its filter. As in `makeOrders`, the user can sort each column.
import type { TOC } from '@ember/component/template-only'
import type { GridColumns, LatticeColumnArgs } from '@ember-lattice/ember'
import { GridColumnMenu } from '@ember-lattice/ui'
import type { Order } from './fixtures.ts'

export interface OrderColumnsSignature {
  Args: {
    /** The declarations that the grid yields: `as |g|`. */
    g: GridColumns<Order>
    /** True: the column menu is at the end of each leaf header (`@headerEnd`). */
    headerMenus?: boolean
    /** A component in place of the text of each leaf header (`@headerLabel`). */
    headerLabel?: LatticeColumnArgs['headerLabel']
  }
}

const OrderColumns: TOC<OrderColumnsSignature> = <template>
  {{#let (if @headerMenus GridColumnMenu) as |menu|}}
    <@g.ColumnGroup @id="who" @label="Who" as |who|>
      <who.Column
        @id="customer"
        @label="Customer"
        @filterFn="node"
        @filter="text"
        @sortable={{true}}
        @headerEnd={{menu}}
        @headerLabel={{@headerLabel}}
      />
      <who.Column
        @id="city"
        @label="City"
        @filterFn="node"
        @filter="set"
        @sortable={{true}}
        @headerEnd={{menu}}
        @headerLabel={{@headerLabel}}
      />
    </@g.ColumnGroup>
    <@g.Column
      @id="amount"
      @label="Amount"
      @filterFn="node"
      @filter="number"
      @sortFn="basic"
      @sortable={{true}}
      @headerEnd={{menu}}
      @headerLabel={{@headerLabel}}
    />
    <@g.Column
      @id="placed"
      @label="Placed"
      @filterFn="node"
      @filter="date"
      @sortable={{true}}
      @headerEnd={{menu}}
      @headerLabel={{@headerLabel}}
    />
    <@g.Column
      @id="sku"
      @label="SKU"
      @filterFn="node"
      @filter="set"
      @sortable={{true}}
      @headerEnd={{menu}}
      @headerLabel={{@headerLabel}}
    />
  {{/let}}
</template>

export default OrderColumns
