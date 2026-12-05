// The columns of `makeSalesTable` in the template form (ADR 0028), for the chart tests. Put
// `<SalesColumns>` in the block of a `LatticeGrid` with `@data={{SALES}}`,
// `@getRowId={{salesId}}` and `@features={{features}}`. It declares Month, Sales, Cost and Trend.
// As in `makeSalesTable`, the user can sort each column.
import type { TOC } from '@ember/component/template-only'
import type { GridColumns, LatticeColumnMeta } from '@ember-lattice/ember'
import type { Sales } from './fixtures.ts'

export interface SalesColumnsSignature {
  Args: {
    /** The declarations that the grid yields: `as |g|`. */
    g: GridColumns<Sales>
    /** The cell of the Trend column: a sparkline. With no cell, the cell shows the values. */
    trendCell?: LatticeColumnMeta['cell']
  }
}

const SalesColumns: TOC<SalesColumnsSignature> = <template>
  <@g.Column @id="month" @label="Month" @sortFn="basic" @sortable={{true}} />
  <@g.Column @id="sales" @label="Sales" @sortFn="basic" @sortable={{true}} />
  <@g.Column @id="cost" @label="Cost" @sortFn="basic" @sortable={{true}} />
  {{#if @trendCell}}
    <@g.Column
      @id="trend"
      @label="Trend"
      @sortable={{true}}
      @cell={{@trendCell}}
      @cellKind="cheap"
    />
  {{else}}
    <@g.Column @id="trend" @label="Trend" @sortable={{true}} />
  {{/if}}
</template>

export default SalesColumns
