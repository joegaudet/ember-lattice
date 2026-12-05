import type { ComponentLike } from '@glint/template'
import type {
  ControlComponent,
  ControlName,
  ControlSignature,
  Validator,
} from '@ember-formwright/ember'
import type { RichSelectItemSignature } from './rich-select.gts'

export { EditController } from './controller.ts'
export type {
  EditCell,
  EditControllerOptions,
  OnCellEdit,
  UpdateOp,
  UpdateResult,
} from './controller.ts'
export { default as CellEditor } from './cell-editor.gts'

/**
 * The signature of a component as `editor` in `meta.lattice`: the Formwright control args. The
 * grid gives `@id` (put it on the real input), `@label`, `@value`, `@onChange` and `@invalid`.
 */
export type CustomEditorSignature<V = unknown> = ControlSignature<V>
export { default as RowEditor } from './row-editor.gts'
export type { RowEditorSignature } from './row-editor.gts'
export { EditMachine, EditState } from './machine.ts'
export { fillSeries } from './series.ts'
export { rangeSummary } from './summary.ts'
export type { RangeSummary } from './summary.ts'
export { parseTsv } from './tsv.ts'
export { UndoStack } from './undo.ts'

declare module '@ember-lattice/ember' {
  /** The column options of editing, in `columnDef.meta.lattice`. */
  interface LatticeColumnMeta {
    /** The editor: a Formwright control name, or a component with its `ControlSignature`. */
    editor?: ControlName | ControlComponent
    /**
     * With `meta.columnType` and no `editor`: the column is editable with the control of its
     * type (number, date, datetime, checkbox, a select of the enum values, an input for text).
     */
    editable?: boolean
    /** A Standard Schema (or a Formwright validator function) for the value. */
    schema?: Validator
    /** Makes a value from a text: a typed key, a paste. Default: the text. */
    parse?: (text: string) => unknown
    /** The options of a `select` or `RichSelect` editor. */
    options?: readonly unknown[]
    /** `RichSelect`: loads the options for a text, from a server. */
    search?: (text: string) => Promise<readonly unknown[]>
    /** `RichSelect`: the component of each option. */
    optionComponent?: ComponentLike<RichSelectItemSignature>
  }
  /** The args of editing on `<g.Column>`: each one goes to `meta.lattice` (ADR 0028). */
  interface LatticeColumnArgs {
    /** The editor: a Formwright control name, or a component with its `ControlSignature`. */
    editor?: ControlName | ControlComponent
    /** With `@type` and no `@editor`: the column is editable with the control of its type. */
    editable?: boolean
    /** A Standard Schema (or a Formwright validator function) for the value. */
    schema?: Validator
    /** Makes a value from a text: a typed key, a paste. Default: the text. */
    parse?: (text: string) => unknown
    /** The options of a `select` or `RichSelect` editor. */
    options?: readonly unknown[]
    /** `RichSelect`: loads the options for a text, from a server. */
    search?: (text: string) => Promise<readonly unknown[]>
    /** `RichSelect`: the component of each option. */
    optionComponent?: ComponentLike<RichSelectItemSignature>
  }
}
export { default as RichSelect } from './rich-select.gts'
export type {
  RichSelectArgs,
  RichSelectItemSignature,
  RichSelectSignature,
} from './rich-select.gts'
