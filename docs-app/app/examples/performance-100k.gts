import {
  columnSizingFeature,
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'

interface Row {
  index: number
}

// 100,000 rows and 30 columns. Each value comes from the row and the column index, so the
// table keeps no value array. Only the rows and the columns in view are in the DOM.
const columns = Array.from({ length: 30 }, (_, col) => ({
  id: `c${col}`,
  header: `Column ${col}`,
  size: 110,
  sortFn: 'basic' as const,
  accessorFn: (row: Row) => (col === 0 ? row.index : `${row.index}:${col}`),
}))

const table = constructTable({
  features: tableFeatures({
    coreReactivityFeature: emberReactivityBindings(),
    columnSizingFeature,
    rowSortingFeature,
    sortedRowModel: createSortedRowModel(),
    sortFns: { basic: sortFn_basic },
  }),
  data: Array.from({ length: 100_000 }, (_, index) => ({ index })),
  getRowId: row => String(row.index),
  columns,
})

<template>
  <div class='demo-frame demo-frame-tall'><LatticeGrid @table={{table}} @label='Big table' /></div>
</template>
