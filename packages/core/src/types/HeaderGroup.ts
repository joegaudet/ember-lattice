// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/HeaderGroup.ts @ 9.3.1.
import type { HeaderGroup_Header } from '../core/headers/coreHeadersFeature.types.ts'
import type { TableFeatures } from './TableFeatures.ts'
import type { RowData } from './type-utils.ts'

export interface HeaderGroup_Core<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> extends HeaderGroup_Header<TFeatures, TData> {}

export interface HeaderGroup<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> extends HeaderGroup_Core<TFeatures, TData> {}
