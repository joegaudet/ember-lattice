// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/RowModel.ts @ 9.3.1.
import type { CachedRowModel_Faceted } from '../features/column-faceting/columnFacetingFeature.types.ts'
import type { CachedRowModel_Grouped } from '../features/column-grouping/columnGroupingFeature.types.ts'
import type { CachedRowModel_Filtered } from '../features/column-filtering/columnFilteringFeature.types.ts'
import type { CachedRowModel_Core } from '../core/row-models/coreRowModelsFeature.types.ts'
import type { CachedRowModel_Expanded } from '../features/row-expanding/rowExpandingFeature.types.ts'
import type { CachedRowModel_Paginated } from '../features/row-pagination/rowPaginationFeature.types.ts'
import type { CachedRowModel_Sorted } from '../features/row-sorting/rowSortingFeature.types.ts'
import type { RowData } from './type-utils.ts'
import type { ExtractFeatureMapTypes, TableFeatures } from './TableFeatures.ts'

export interface CachedRowModels_FeatureMap<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> {
  columnFacetingFeature: CachedRowModel_Faceted<TFeatures, TData>
  columnFilteringFeature: CachedRowModel_Filtered<TFeatures, TData>
  rowExpandingFeature: CachedRowModel_Expanded<TFeatures, TData>
  columnGroupingFeature: CachedRowModel_Grouped<TFeatures, TData>
  rowPaginationFeature: CachedRowModel_Paginated<TFeatures, TData>
  rowSortingFeature: CachedRowModel_Sorted<TFeatures, TData>
}

export type CachedRowModels<TFeatures extends TableFeatures, TData extends RowData> = Partial<
  CachedRowModel_Core<TFeatures, TData>
> &
  ExtractFeatureMapTypes<TFeatures, CachedRowModels_FeatureMap<TFeatures, TData>>

export interface CachedRowModel_All<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData = RowData,
> extends Partial<
  CachedRowModel_Core<TFeatures, TData> &
    CachedRowModel_Expanded<TFeatures, TData> &
    CachedRowModel_Faceted<TFeatures, TData> &
    CachedRowModel_Filtered<TFeatures, TData> &
    CachedRowModel_Grouped<TFeatures, TData> &
    CachedRowModel_Paginated<TFeatures, TData> &
    CachedRowModel_Sorted<TFeatures, TData>
> {}
