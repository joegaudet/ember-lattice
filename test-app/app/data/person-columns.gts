// The people columns of the server row model tests, in the template form (ADR 0028). Put
// `<PersonColumns>` in the block of a `LatticeGrid` with `@rowModel` (a `forGrid` function of
// `@ember-lattice/data`) and `@features={{serverFeatures}}`. It declares Name, Team and Salary.
// As in the engine form, the user can sort each column.
import type { TOC } from '@ember/component/template-only'
import type { GridColumns } from '@ember-lattice/ember'
import type { Person } from './fixtures.ts'

export interface PersonColumnsSignature {
  Args: {
    /** The declarations that the grid yields: `as |g|`. */
    g: GridColumns<Person>
  }
}

const PersonColumns: TOC<PersonColumnsSignature> = <template>
  <@g.Column @id="name" @label="Name" @size={{160}} @sortable={{true}} />
  <@g.Column @id="team" @label="Team" @size={{100}} @sortable={{true}} />
  <@g.Column @id="salary" @label="Salary" @size={{100}} @sortable={{true}} />
</template>

export default PersonColumns
