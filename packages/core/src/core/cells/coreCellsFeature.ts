// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/core/cells/coreCellsFeature.ts @ 9.3.1.
import { assignPrototypeAPIs } from '../../utils.ts'
import { cell_getContext, cell_getValue, cell_renderValue } from './coreCellsFeature.utils.ts'
import type { TableFeature } from '../../types/TableFeatures.ts'

/**
 * Core feature that adds cell value, render, and context APIs.
 */
export const coreCellsFeature: TableFeature = {
  assignCellPrototype: (prototype, table) => {
    assignPrototypeAPIs('coreCellsFeature', prototype, table, {
      cell_getValue: {
        fn: cell => cell_getValue(cell),
      },
      cell_renderValue: {
        fn: cell => cell_renderValue(cell),
      },
      cell_getContext: {
        fn: cell => cell_getContext(cell),
        memoDeps: cell => [cell],
      },
    })
  },
}
