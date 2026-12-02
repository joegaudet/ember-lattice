import type { ControlComponent, ControlName, Validator } from '@ember-formwright/ember'

export { EditController } from './controller.ts'
export type {
  EditCell,
  EditControllerOptions,
  OnCellEdit,
  UpdateOp,
  UpdateResult,
} from './controller.ts'
export { default as CellEditor } from './cell-editor.gts'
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
    /** A Standard Schema (or a Formwright validator function) for the value. */
    schema?: Validator
    /** Makes a value from a text: a typed key, a paste. Default: the text. */
    parse?: (text: string) => unknown
    /** The options of a `select` editor. */
    options?: readonly unknown[]
  }
}
