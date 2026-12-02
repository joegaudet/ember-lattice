// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/features/stockFeatures.ts @ 9.3.1.
import { cellSelectionFeature } from './cell-selection/cellSelectionFeature.ts'
import { cellSpanningFeature } from './cell-spanning/cellSpanningFeature.ts'
import { columnFacetingFeature } from './column-faceting/columnFacetingFeature.ts'
import { rowAggregationFeature } from './row-aggregation/rowAggregationFeature.ts'
import { columnFilteringFeature } from './column-filtering/columnFilteringFeature.ts'
import { columnGroupingFeature } from './column-grouping/columnGroupingFeature.ts'
import { columnOrderingFeature } from './column-ordering/columnOrderingFeature.ts'
import { columnPinningFeature } from './column-pinning/columnPinningFeature.ts'
import { columnResizingFeature } from './column-resizing/columnResizingFeature.ts'
import { columnSizingFeature } from './column-sizing/columnSizingFeature.ts'
import { columnVisibilityFeature } from './column-visibility/columnVisibilityFeature.ts'
import { globalFilteringFeature } from './global-filtering/globalFilteringFeature.ts'
import { rowExpandingFeature } from './row-expanding/rowExpandingFeature.ts'
import { rowPaginationFeature } from './row-pagination/rowPaginationFeature.ts'
import { rowPinningFeature } from './row-pinning/rowPinningFeature.ts'
import { rowSelectionFeature } from './row-selection/rowSelectionFeature.ts'
import { rowSortingFeature } from './row-sorting/rowSortingFeature.ts'

export interface StockFeatures {
  cellSelectionFeature: typeof cellSelectionFeature
  cellSpanningFeature: typeof cellSpanningFeature
  columnFacetingFeature: typeof columnFacetingFeature
  columnFilteringFeature: typeof columnFilteringFeature
  columnGroupingFeature: typeof columnGroupingFeature
  columnOrderingFeature: typeof columnOrderingFeature
  columnPinningFeature: typeof columnPinningFeature
  columnResizingFeature: typeof columnResizingFeature
  columnSizingFeature: typeof columnSizingFeature
  columnVisibilityFeature: typeof columnVisibilityFeature
  globalFilteringFeature: typeof globalFilteringFeature
  rowAggregationFeature: typeof rowAggregationFeature
  rowExpandingFeature: typeof rowExpandingFeature
  rowPaginationFeature: typeof rowPaginationFeature
  rowPinningFeature: typeof rowPinningFeature
  rowSelectionFeature: typeof rowSelectionFeature
  rowSortingFeature: typeof rowSortingFeature
}

/**
 * The complete set of stock optional table features.
 *
 * Use individual feature exports for tree-shaking, or this aggregate when a table should include every built-in feature.
 */
export const stockFeatures: StockFeatures = {
  cellSelectionFeature,
  cellSpanningFeature,
  columnFacetingFeature,
  columnFilteringFeature,
  columnGroupingFeature,
  columnOrderingFeature,
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  globalFilteringFeature,
  rowAggregationFeature,
  rowExpandingFeature,
  rowPaginationFeature,
  rowPinningFeature,
  rowSelectionFeature,
  rowSortingFeature,
} as const
