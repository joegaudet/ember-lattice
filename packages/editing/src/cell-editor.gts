// The cell editor: the Formwright control of the column (`meta.lattice.editor`), a control name
// or a component with the Formwright `ControlSignature`.
import Component from '@glimmer/component'
import is from '@sindresorhus/is'
import { lookupControl } from '@ember-formwright/ember'
import type { EditCell } from './controller.ts'

/** The args that the grid gives its editor (the grid `GridEditorSignature`). */
export interface CellEditorSignature {
  Args: {
    cell: EditCell
    id: string
    label: string
    value: unknown
    onChange: (value: unknown) => void
    invalid: boolean
  }
}

export default class CellEditor extends Component<CellEditorSignature> {
  get meta() {
    return this.args.cell.column.columnDef.meta?.lattice
  }

  get Control() {
    const editor = this.meta?.editor
    return is.string(editor) ? lookupControl(editor) : editor
  }

  /** The control name: Formwright controls such as `input` read their kind from it. */
  get type() {
    const editor = this.meta?.editor
    return is.string(editor) ? editor : 'custom'
  }

  <template>
    {{#if this.Control}}
      <this.Control
        @id={{@id}}
        @name={{@id}}
        @type={{this.type}}
        @value={{@value}}
        @onChange={{@onChange}}
        @invalid={{@invalid}}
        @options={{this.meta.options}}
        aria-label={{@label}}
      />
    {{/if}}
  </template>
}
