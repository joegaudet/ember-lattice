// The engine seam (plan 8.3). Every op and every change is plain JSON, so it can go to a worker
// and over the wire. Ops name rows, columns and sheets by ID, never by index.

/** A computed or raw cell value. An error is its own variant, for example `{ error: '#DIV/0!' }`. */
export type CellValue = number | string | boolean | null | { error: string }

/** A cell position by IDs. */
export interface CellRef {
  sheet: string
  row: string
  col: string
}

/** A rectangle by the IDs of its top-left and bottom-right cells. */
export interface RangeRef {
  sheet: string
  start: { row: string; col: string }
  end: { row: string; col: string }
}

export interface CellStyle {
  bold?: boolean
  italic?: boolean
  underline?: boolean
  strike?: boolean
  color?: string
  fill?: string
  align?: 'left' | 'center' | 'right'
  valign?: 'top' | 'middle' | 'bottom'
  wrap?: boolean
  border?: { top?: string; right?: string; bottom?: string; left?: string }
}

export type SheetOp =
  /** `formula` is in the stored ID form and starts with `=`. Without both, the cell is cleared. */
  | {
      type: 'setCell'
      sheet: string
      row: string
      col: string
      value?: CellValue
      formula?: string
    }
  /** Inserts new row IDs before the row `before`, or at the end when `before` is null. */
  | { type: 'insertRows'; sheet: string; ids: string[]; before: string | null }
  | { type: 'deleteRows'; sheet: string; ids: string[] }
  | { type: 'insertCols'; sheet: string; ids: string[]; before: string | null }
  | { type: 'deleteCols'; sheet: string; ids: string[] }
  /** An Excel number format code, or null for General. */
  | { type: 'setFormat'; range: RangeRef; format: string | null }
  | { type: 'setStyle'; range: RangeRef; style: CellStyle | null }
  | { type: 'merge'; range: RangeRef }
  | { type: 'unmerge'; range: RangeRef }
  /** A named range. `ref` is a stored formula without `=`; null removes the name. */
  | { type: 'setName'; name: string; ref: string | null }
  | { type: 'addSheet'; id: string; name: string; rows: string[]; cols: string[] }
  | { type: 'removeSheet'; id: string }
  | { type: 'renameSheet'; id: string; name: string }

export interface CellData {
  row: string
  col: string
  value?: CellValue
  /** The stored ID form, with `=`. */
  formula?: string
}

export interface SheetData {
  id: string
  name: string
  rows: string[]
  cols: string[]
  cells: CellData[]
}

export interface SheetDoc {
  sheets: SheetData[]
  names?: { name: string; ref: string }[]
}

/** One computed value that changed. */
export interface CellChange extends CellRef {
  value: CellValue
}

export interface FunctionInfo {
  name: string
  /** The help form, for example `ROUND(number, num_digits)`. `[x]` is optional. */
  signature?: string
}

/** The cells an engine reads again after each recalc, when it cannot list the changes itself. */
export interface WatchRange {
  sheet: string
  rows: string[]
  cols: string[]
}

export interface FormulaEngine {
  load(doc: SheetDoc): Promise<void>
  /** Applies the ops and gives the computed values that changed. */
  apply(ops: SheetOp[]): Promise<CellChange[]>
  /** Evaluates a stored formula as if it is on `sheet`, without a change to the document. */
  evaluate(sheet: string, formula: string): Promise<CellValue>
  /** The function names, for the formula bar help. */
  functions(): FunctionInfo[]
  /**
   * Limits the change diff to these ranges (for example, the viewport), or null for all cells
   * with content. Gives the current values of the watched cells. Optional: an engine that
   * lists its own changes does not need it.
   */
  watch?(ranges: WatchRange[] | null): Promise<CellChange[]>
  dispose?(): void
}
