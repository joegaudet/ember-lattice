// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/Column.ts @ 9.3.1.
import type { Table_Internal } from './Table.ts'
import type { Column_RowSorting } from '../features/row-sorting/rowSortingFeature.types.ts'
import type { Column_RowAggregation } from '../features/row-aggregation/rowAggregationFeature.types.ts'
import type { Column_ColumnFaceting } from '../features/column-faceting/columnFacetingFeature.types.ts'
import type { Column_ColumnFiltering } from '../features/column-filtering/columnFilteringFeature.types.ts'
import type { Column_ColumnGrouping } from '../features/column-grouping/columnGroupingFeature.types.ts'
import type { Column_ColumnOrdering } from '../features/column-ordering/columnOrderingFeature.types.ts'
import type { Column_GlobalFiltering } from '../features/global-filtering/globalFilteringFeature.types.ts'
import type { Column_ColumnPinning } from '../features/column-pinning/columnPinningFeature.types.ts'
import type { Column_ColumnResizing } from '../features/column-resizing/columnResizingFeature.types.ts'
import type { Column_ColumnSizing } from '../features/column-sizing/columnSizingFeature.types.ts'
import type { Column_ColumnVisibility } from '../features/column-visibility/columnVisibilityFeature.types.ts'
import type { ColumnDefBase_All } from './ColumnDef.ts'
import type { RowData } from './type-utils.ts'
import type { ExtractFeatureMapTypes, TableFeatures } from './TableFeatures.ts'
import type { Column_Column } from '../core/columns/coreColumnsFeature.types.ts'

export interface Column_Core<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
  TValue = unknown,
> extends Column_Column<TFeatures, TData, TValue> {}

export interface Column_FeatureMap<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> {
  rowAggregationFeature: Column_RowAggregation<TFeatures, TData>
  columnFacetingFeature: Column_ColumnFaceting<TFeatures, TData>
  columnFilteringFeature: Column_ColumnFiltering<TFeatures, TData>
  columnGroupingFeature: Column_ColumnGrouping
  columnOrderingFeature: Column_ColumnOrdering
  columnPinningFeature: Column_ColumnPinning
  columnResizingFeature: Column_ColumnResizing
  columnSizingFeature: Column_ColumnSizing
  columnVisibilityFeature: Column_ColumnVisibility
  globalFilteringFeature: Column_GlobalFiltering
  rowSortingFeature: Column_RowSorting<TFeatures, TData>
}

export type Column<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue = unknown,
> = Column_Core<TFeatures, TData, TValue> &
  ExtractFeatureMapTypes<TFeatures, Column_FeatureMap<TFeatures, TData>>

export interface Column_Internal<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
  TValue = unknown,
> extends Omit<Column_Core<TFeatures, TData, TValue>, 'columnDef' | 'table'> {
  columnDef: ColumnDefBase_All<TFeatures, TData, TValue>
  table: Table_Internal<TFeatures, TData>
}
