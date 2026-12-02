import { defineRegistry } from '@ember-marquetry/ember'
import type { FormulaEngine } from '@ember-lattice/formula'
import { latticeSheetCatalog } from './sheet-catalog.ts'
import { sheetComponent } from './lattice-sheet.gts'

export {
  latticeSheetCatalog,
  latticeSheetDefinitions,
  type LatticeSheetDefinitions,
} from './sheet-catalog.ts'
export { toWorkbook } from './lattice-sheet.gts'

/**
 * The registry of `latticeSheetCatalog`. `engine` makes a formula engine for each sheet, for
 * example `() => createWorkerEngine(new Worker(...))` from `@ember-lattice/formula-ironcalc`.
 */
export function createLatticeSheetRegistry(options: { engine: () => FormulaEngine }) {
  return defineRegistry(latticeSheetCatalog, { LatticeSheet: sheetComponent(options.engine) })
}
