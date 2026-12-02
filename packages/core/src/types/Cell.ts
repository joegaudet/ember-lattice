// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/Cell.ts @ 9.3.1.
import type { Cell_CellSelection } from '../features/cell-selection/cellSelectionFeature.types.ts'
import type { Cell_CellSpanning } from '../features/cell-spanning/cellSpanningFeature.types.ts'
import type { Cell_ColumnGrouping } from '../features/column-grouping/columnGroupingFeature.types.ts'
import type { Cell_RowAggregation } from '../features/row-aggregation/rowAggregationFeature.types.ts'
import type { CellData, RowData } from './type-utils.ts'
import type { ExtractFeatureMapTypes, TableFeatures } from './TableFeatures.ts'
import type { Cell_Cell } from '../core/cells/coreCellsFeature.types.ts'

export interface Cell_Core<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
  TValue extends CellData = CellData,
> extends Cell_Cell<TFeatures, TData, TValue> {}

export interface Cell_FeatureMap {
  cellSelectionFeature: Cell_CellSelection
  cellSpanningFeature: Cell_CellSpanning
  columnGroupingFeature: Cell_ColumnGrouping
  rowAggregationFeature: Cell_RowAggregation
}

export type Cell<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = Cell_Core<TFeatures, TData, TValue> & ExtractFeatureMapTypes<TFeatures, Cell_FeatureMap>
