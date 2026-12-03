// The row editor of a full-row edit: the Formwright control of each editable column, over its
// cell. Tab moves between the controls, as in a form. The grid places each field on its cell.
import { fn as partial, get, hash as record } from '@ember/helper'
import type { TOC } from '@ember/component/template-only'
import type { GridColumn, GridRow } from '@ember-lattice/ember'
import CellEditor from './cell-editor.gts'

/** The args that the grid gives its row editor (the grid `GridRowEditorSignature`). */
export interface RowEditorSignature {
  Args: {
    row: GridRow
    fields: ReadonlyArray<{ column: GridColumn; id: string; label: string }>
    values: Readonly<Record<string, unknown>>
    onChange: (columnId: string, value: unknown) => void
  }
}

const RowEditor: TOC<RowEditorSignature> = <template>
  {{#each @fields key='id' as |field|}}
    <div class='lt-row-editor-field' data-column-id={{field.column.id}}>
      <CellEditor
        @cell={{record row=@row column=field.column}}
        @id={{field.id}}
        @label={{field.label}}
        @value={{get @values field.column.id}}
        @onChange={{partial @onChange field.column.id}}
        @invalid={{false}}
      />
    </div>
  {{/each}}
</template>

export default RowEditor
