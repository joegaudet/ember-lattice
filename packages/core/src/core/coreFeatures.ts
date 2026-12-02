// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/core/coreFeatures.ts @ 9.3.1.
import { coreCellsFeature } from './cells/coreCellsFeature.ts'
import { coreColumnsFeature } from './columns/coreColumnsFeature.ts'
import { coreHeadersFeature } from './headers/coreHeadersFeature.ts'
import { coreRowModelsFeature } from './row-models/coreRowModelsFeature.ts'
import { coreRowsFeature } from './rows/coreRowsFeature.ts'
import { coreTablesFeature } from './table/coreTablesFeature.ts'
import type { TableReactivityBindings } from '../reactivity.ts'

export interface CoreFeatures {
  coreReactivityFeature?: TableReactivityBindings
  coreCellsFeature: typeof coreCellsFeature
  coreColumnsFeature: typeof coreColumnsFeature
  coreHeadersFeature: typeof coreHeadersFeature
  coreRowModelsFeature: typeof coreRowModelsFeature
  coreRowsFeature: typeof coreRowsFeature
  coreTablesFeature: typeof coreTablesFeature
}

/**
 * The built-in core feature set required by every table.
 *
 * These features provide table, column, row, header, cell, and core row-model behavior before optional feature plugins are added.
 */
export const coreFeatures: CoreFeatures = {
  coreCellsFeature,
  coreColumnsFeature,
  coreHeadersFeature,
  coreRowModelsFeature,
  coreRowsFeature,
  coreTablesFeature,
}
