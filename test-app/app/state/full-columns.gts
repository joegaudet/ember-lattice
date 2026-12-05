// The columns of the full table in the template form (ADR 0028), for the state tests. Put
// `<FullColumns>` in the block of a `LatticeGrid` with `@data={{FULL_ROWS}}`,
// `@getRowId={{fullRowId}}` and `@features={{fullFeatures}}`. It declares the columns a, b, c
// and d. Each cell shows the ID of its column.
import type { TOC } from '@ember/component/template-only'
import type { GridColumns } from '@ember-lattice/ember'
import { letterOf } from './fixtures.ts'
import type { FullRow } from './fixtures.ts'

export interface FullColumnsSignature {
  Args: {
    /** The declarations that the grid yields: `as |g|`. */
    g: GridColumns<FullRow>
  }
}

const FullColumns: TOC<FullColumnsSignature> = <template>
  <@g.Column @id="a" @label="a" @value={{letterOf.a}} @sortable={{true}} />
  <@g.Column @id="b" @label="b" @value={{letterOf.b}} @sortable={{true}} />
  <@g.Column @id="c" @label="c" @value={{letterOf.c}} @sortable={{true}} />
  <@g.Column @id="d" @label="d" @value={{letterOf.d}} @sortable={{true}} />
</template>

export default FullColumns
