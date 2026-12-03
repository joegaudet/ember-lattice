// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/core/table/coreTablesFeature.ts @ 9.3.1.
import { assignTableAPIs } from '../../utils.ts'
import { table_reset, table_setOptions } from './coreTablesFeature.utils.ts'
import type { TableFeature } from '../../types/TableFeatures.ts'

/**
 * Core feature that adds base table instance APIs such as reset and setOptions.
 */
export const coreTablesFeature: TableFeature = {
  constructTableAPIs: table => {
    assignTableAPIs('coreTablesFeature', table, {
      table_reset: {
        fn: () => table_reset(table),
      },
      table_setOptions: {
        fn: updater => table_setOptions(table, updater),
      },
    })
  },
}
