// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/TableState.ts @ 9.3.1.
import type { TableState_CellSelection } from '../features/cell-selection/cellSelectionFeature.types.ts'
import type { TableState_ColumnFiltering } from '../features/column-filtering/columnFilteringFeature.types.ts'
import type { TableState_ColumnGrouping } from '../features/column-grouping/columnGroupingFeature.types.ts'
import type { TableState_ColumnOrdering } from '../features/column-ordering/columnOrderingFeature.types.ts'
import type { TableState_ColumnPinning } from '../features/column-pinning/columnPinningFeature.types.ts'
import type { TableState_ColumnPivoting } from '../features/column-pivoting/columnPivotingFeature.types.ts'
import type { TableState_ColumnResizing } from '../features/column-resizing/columnResizingFeature.types.ts'
import type { TableState_ColumnSizing } from '../features/column-sizing/columnSizingFeature.types.ts'
import type { TableState_ColumnVisibility } from '../features/column-visibility/columnVisibilityFeature.types.ts'
import type { TableState_GlobalFiltering } from '../features/global-filtering/globalFilteringFeature.types.ts'
import type { TableState_RowExpanding } from '../features/row-expanding/rowExpandingFeature.types.ts'
import type { TableState_RowPagination } from '../features/row-pagination/rowPaginationFeature.types.ts'
import type { TableState_RowPinning } from '../features/row-pinning/rowPinningFeature.types.ts'
import type { TableState_RowSelection } from '../features/row-selection/rowSelectionFeature.types.ts'
import type { TableState_RowSorting } from '../features/row-sorting/rowSortingFeature.types.ts'
import type { ExtractFeatureMapTypes, TableFeatures } from './TableFeatures.ts'

export interface TableState_FeatureMap {
  cellSelectionFeature: TableState_CellSelection
  columnFilteringFeature: TableState_ColumnFiltering
  columnGroupingFeature: TableState_ColumnGrouping
  columnOrderingFeature: TableState_ColumnOrdering
  columnPinningFeature: TableState_ColumnPinning
  columnPivotingFeature: TableState_ColumnPivoting
  columnResizingFeature: TableState_ColumnResizing
  columnSizingFeature: TableState_ColumnSizing
  columnVisibilityFeature: TableState_ColumnVisibility
  globalFilteringFeature: TableState_GlobalFiltering
  rowExpandingFeature: TableState_RowExpanding
  rowPaginationFeature: TableState_RowPagination
  rowPinningFeature: TableState_RowPinning
  rowSelectionFeature: TableState_RowSelection
  rowSortingFeature: TableState_RowSorting
}

/**
 * Complete table state for a specific feature set.
 *
 * State slices are included only when their feature is present in `TFeatures`,
 * then custom feature/plugin state is mixed in.
 */
export type TableState<TFeatures extends TableFeatures> = ExtractFeatureMapTypes<
  TFeatures,
  TableState_FeatureMap
>

/**
 * Internal broad state shape containing every registered feature state slice.
 *
 * Feature internals use this when they may need to inspect optional slices owned
 * by other features.
 */
export interface TableState_All extends Partial<
  TableState_CellSelection &
    TableState_ColumnFiltering &
    TableState_ColumnGrouping &
    TableState_ColumnOrdering &
    TableState_ColumnPinning &
    TableState_ColumnPivoting &
    TableState_ColumnResizing &
    TableState_ColumnSizing &
    TableState_ColumnVisibility &
    TableState_GlobalFiltering &
    TableState_RowExpanding &
    TableState_RowPagination &
    TableState_RowPinning &
    TableState_RowSelection &
    TableState_RowSorting
> {}
