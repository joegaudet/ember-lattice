// The sales columns of the row feature tests, in the template form (ADR 0028). Put `<SaleColumns>`
// in the block of a `LatticeGrid` with `@data` (`SALES`, `TREE` or `manySales`),
// `@getRowId={{saleId}}` and `@features={{rowFeatures}}`. Tree data also needs
// `@tableOptions={{treeOptions}}`. It declares Region, City and Amount. A group row shows the sum
// of the amounts.
import type { TOC } from '@ember/component/template-only'
import type { GridColumns, LatticeColumnArgs } from '@ember-lattice/ember'
import type { Sale } from './row-fixtures.ts'

export interface SaleColumnsSignature {
  Args: {
    /** The declarations that the grid yields: `as |g|`. */
    g: GridColumns<Sale>
    /** The editor of each column (`@editor`), for a test of the editing of a grouped grid. */
    editor?: LatticeColumnArgs['editor']
  }
}

const SaleColumns: TOC<SaleColumnsSignature> = <template>
  <@g.Column @id="region" @label="Region" @size={{120}} @editor={{@editor}} />
  <@g.Column @id="city" @label="City" @size={{120}} @editor={{@editor}} />
  <@g.Column @id="amount" @label="Amount" @size={{100}} @aggregate="sum" @editor={{@editor}} />
</template>

export default SaleColumns
