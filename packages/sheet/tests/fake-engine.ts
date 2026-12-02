// A `FormulaEngine` for the model tests. The test sets the changes and the evaluate results.
import type {
  CellChange,
  CellValue,
  FormulaEngine,
  SheetDoc,
  SheetOp,
  WatchRange,
} from '@ember-lattice/formula'

export class FakeEngine implements FormulaEngine {
  loaded: SheetDoc | undefined
  applied: SheetOp[][] = []
  evaluated: [string, string][] = []
  /** The result of the next `apply`. */
  next: CellChange[] = []
  /** The result of `watch`, after `load`. */
  initial: CellChange[] = []
  result: (sheet: string, formula: string) => CellValue = () => null

  async load(doc: SheetDoc) {
    this.loaded = doc
  }

  async apply(ops: SheetOp[]) {
    this.applied.push(ops)
    const out = this.next
    this.next = []
    return out
  }

  async evaluate(sheet: string, formula: string) {
    this.evaluated.push([sheet, formula])
    return this.result(sheet, formula)
  }

  functions() {
    return [{ name: 'SUM' }]
  }

  async watch(_ranges: WatchRange[] | null) {
    return this.initial
  }
}
