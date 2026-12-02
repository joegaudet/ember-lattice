// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/Header.ts @ 9.3.1.
import type { Header_ColumnSizing } from '../features/column-sizing/columnSizingFeature.types.ts'
import type { CellData, RowData } from './type-utils.ts'
import type { ExtractFeatureMapTypes, TableFeatures } from './TableFeatures.ts'
import type { Header_Header } from '../core/headers/coreHeadersFeature.types.ts'
import type { Header_ColumnResizing } from '../features/column-resizing/columnResizingFeature.types.ts'

export interface Header_Core<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
  TValue extends CellData = CellData,
> extends Header_Header<TFeatures, TData, TValue> {}

export interface Header_FeatureMap {
  columnSizingFeature: Header_ColumnSizing
  columnResizingFeature: Header_ColumnResizing
}

export type Header<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = Header_Core<TFeatures, TData, TValue> & ExtractFeatureMapTypes<TFeatures, Header_FeatureMap>
