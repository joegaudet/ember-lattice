// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/RowModelFns.ts @ 9.3.1.
import type { RowModelFns_RowSorting } from '../features/row-sorting/rowSortingFeature.types.ts'
import type { RowModelFns_RowAggregation } from '../features/row-aggregation/rowAggregationFeature.types.ts'
import type { RowData } from './type-utils.ts'
import type { RowModelFns_ColumnFiltering } from '../features/column-filtering/columnFilteringFeature.types.ts'
import type { ExtractFeatureMapTypes, TableFeatures } from './TableFeatures.ts'

export interface RowModelFns_Core {}

export interface RowModelFns_FeatureMap<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> {
  rowAggregationFeature: RowModelFns_RowAggregation<TFeatures, TData>
  columnFilteringFeature: RowModelFns_ColumnFiltering<TFeatures, TData>
  rowSortingFeature: RowModelFns_RowSorting<TFeatures, TData>
}

export type RowModelFns<TFeatures extends TableFeatures, TData extends RowData> = Partial<
  ExtractFeatureMapTypes<TFeatures, RowModelFns_FeatureMap<TFeatures, TData>>
>

export interface RowModelFns_All<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> extends Partial<
  RowModelFns_ColumnFiltering<TFeatures, TData> &
    RowModelFns_RowAggregation<TFeatures, TData> &
    RowModelFns_RowSorting<TFeatures, TData>
> {}
