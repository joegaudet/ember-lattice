// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/core/row-models/coreRowModelsFeature.types.ts @ 9.3.1.
import type { Table_RowModels_Faceted } from '../../features/column-faceting/columnFacetingFeature.types.ts'
import type { Table_RowModels_Filtered } from '../../features/column-filtering/columnFilteringFeature.types.ts'
import type { Table_RowModels_Grouped } from '../../features/column-grouping/columnGroupingFeature.types.ts'
import type { Table_RowModels_Expanded } from '../../features/row-expanding/rowExpandingFeature.types.ts'
import type { Table_RowModels_Paginated } from '../../features/row-pagination/rowPaginationFeature.types.ts'
import type { Table_RowModels_Sorted } from '../../features/row-sorting/rowSortingFeature.types.ts'
import type { Row } from '../../types/Row.ts'
import type { TableFeatures } from '../../types/TableFeatures.ts'
import type { RowData } from '../../types/type-utils.ts'

export interface RowModel<in out TFeatures extends TableFeatures, in out TData extends RowData> {
  rows: Array<Row<TFeatures, TData>>
  flatRows: Array<Row<TFeatures, TData>>
  rowsById: Record<string, Row<TFeatures, TData>>
}

export interface CachedRowModel_Core<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> {
  coreRowModel: () => RowModel<TFeatures, TData>
}

export interface Table_RowModels_Core<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> {
  /**
   * Returns the core row model before any processing has been applied.
   */
  getCoreRowModel: () => RowModel<TFeatures, TData>
  /**
   * Returns the final model after all processing from other used features has been applied. This is the row model that is most commonly used for rendering.
   */
  getRowModel: () => RowModel<TFeatures, TData>
}

export type Table_RowModels<
  TFeatures extends TableFeatures,
  TData extends RowData,
> = Table_RowModels_Core<TFeatures, TData> &
  Table_RowModels_Faceted<TFeatures, TData> &
  Table_RowModels_Filtered<TFeatures, TData> &
  Table_RowModels_Grouped<TFeatures, TData> &
  Table_RowModels_Expanded<TFeatures, TData> &
  Table_RowModels_Paginated<TFeatures, TData> &
  Table_RowModels_Sorted<TFeatures, TData>
