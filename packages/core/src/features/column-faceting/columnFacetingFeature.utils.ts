// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/features/column-faceting/columnFacetingFeature.utils.ts @ 9.3.1.
import { makeObjectMap } from '../../utils.ts'
import type { CellData, RowData } from '../../types/type-utils.ts'
import type { FacetedFactory, TableFeatures } from '../../types/TableFeatures.ts'
import type { RowModel } from '../../core/row-models/coreRowModelsFeature.types.ts'
import type { Table_Internal } from '../../types/Table.ts'
import type { Column_Internal } from '../../types/Column.ts'

/**
 * Computes min and max numeric facet values for one column.
 *
 * The configured `facetedMinMaxValues` row-model factory owns the calculation.
 * If no factory is registered, the result is `undefined`.
 *
 * @example
 * ```ts
 * const range = column_getFacetedMinMaxValues(column, table)
 * ```
 */
export function column_getFacetedMinMaxValues<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
>(
  column: Column_Internal<TFeatures, TData, TValue>,
  table: Table_Internal<TFeatures, TData>,
): [number, number] | undefined {
  const facetedMinMaxValues = (table._rowModels.facetedMinMaxValues ??= makeObjectMap())
  let facetedMinMaxValuesFn = facetedMinMaxValues[column.id]

  if (!facetedMinMaxValuesFn) {
    facetedMinMaxValuesFn = facetedMinMaxValues[column.id] =
      facetedFactory<TFeatures, TData, [number, number] | undefined>(
        table,
        'facetedMinMaxValues',
      )?.(table, column.id) ?? (() => undefined)
  }

  return facetedMinMaxValuesFn()
}

/**
 * Computes the row model used to derive one column's facet values.
 *
 * The faceted row model normally applies every other active filter while
 * excluding this column's own filter. If no factory is registered, the
 * pre-filtered row model is returned.
 *
 * @example
 * ```ts
 * const rows = column_getFacetedRowModel(column, table)
 * ```
 */
export function column_getFacetedRowModel<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
>(
  column: Column_Internal<TFeatures, TData, TValue> | undefined,
  table: Table_Internal<TFeatures, TData>,
): RowModel<TFeatures, TData> {
  const columnId = column?.id ?? ''
  const facetedRowModels = (table._rowModels.facetedRowModels ??= makeObjectMap())
  let facetedRowModelFn = facetedRowModels[columnId]

  if (!facetedRowModelFn) {
    facetedRowModelFn = facetedRowModels[columnId] =
      facetedFactory<TFeatures, TData, RowModel<TFeatures, TData>>(table, 'facetedRowModel')?.(
        table,
        columnId,
      ) ?? (() => table.getPreFilteredRowModel())
  }

  return facetedRowModelFn()
}

/**
 * Computes unique facet values and their occurrence counts for one column.
 *
 * The configured `facetedUniqueValues` row-model factory owns the calculation.
 * If no factory is registered, an empty `Map` is returned.
 *
 * @example
 * ```ts
 * const values = column_getFacetedUniqueValues(column, table)
 * ```
 */
export function column_getFacetedUniqueValues<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
>(
  column: Column_Internal<TFeatures, TData, TValue>,
  table: Table_Internal<TFeatures, TData>,
): Map<unknown, number> {
  const facetedUniqueValues = (table._rowModels.facetedUniqueValues ??= makeObjectMap())
  let facetedUniqueValuesFn = facetedUniqueValues[column.id]

  if (!facetedUniqueValuesFn) {
    facetedUniqueValuesFn = facetedUniqueValues[column.id] =
      facetedFactory<TFeatures, TData, Map<unknown, number>>(table, 'facetedUniqueValues')?.(
        table,
        column.id,
      ) ?? createStableEmptyMapFn()
  }

  return facetedUniqueValuesFn()
}

// The no-factory fallback must return the same Map instance on every read so
// consumers can rely on referential stability, matching the stock factories'
// internally memoized results
function createStableEmptyMapFn(): () => Map<unknown, number> {
  const emptyMap = new Map<unknown, number>()
  return () => emptyMap
}

/**
 * Computes min and max numeric facet values for the global filter context.
 *
 * The global context is requested with the internal `__global__` column id. If
 * no factory is registered, the result is `undefined`.
 *
 * @example
 * ```ts
 * const range = table_getGlobalFacetedMinMaxValues(table)
 * ```
 */
export function table_getGlobalFacetedMinMaxValues<
  TFeatures extends TableFeatures,
  TData extends RowData,
>(table: Table_Internal<TFeatures, TData>): undefined | [number, number] {
  if (!table._rowModels.globalFacetedMinMaxValues) {
    table._rowModels.globalFacetedMinMaxValues =
      facetedFactory<TFeatures, TData, [number, number] | undefined>(
        table,
        'facetedMinMaxValues',
      )?.(table, '__global__') ?? (() => undefined)
  }

  const facetedMinMaxValuesFn = table._rowModels.globalFacetedMinMaxValues
  return facetedMinMaxValuesFn()
}

/**
 * Computes the row model used to derive global facet values.
 *
 * The global context is requested with the internal `__global__` column id. If
 * no faceted row-model factory is registered, the pre-filtered row model is
 * returned.
 *
 * @example
 * ```ts
 * const rows = table_getGlobalFacetedRowModel(table)
 * ```
 */
export function table_getGlobalFacetedRowModel<
  TFeatures extends TableFeatures,
  TData extends RowData,
>(table: Table_Internal<TFeatures, TData>): RowModel<TFeatures, TData> {
  if (!table._rowModels.globalFacetedRowModel) {
    table._rowModels.globalFacetedRowModel =
      facetedFactory<TFeatures, TData, RowModel<TFeatures, TData>>(table, 'facetedRowModel')?.(
        table,
        '__global__',
      ) ?? (() => table.getPreFilteredRowModel())
  }

  const facetedRowModelFn = table._rowModels.globalFacetedRowModel
  return facetedRowModelFn()
}

/**
 * Computes unique values and occurrence counts for the global filter context.
 *
 * The global context is requested with the internal `__global__` column id. If
 * no factory is registered, an empty `Map` is returned.
 *
 * @example
 * ```ts
 * const values = table_getGlobalFacetedUniqueValues(table)
 * ```
 */
export function table_getGlobalFacetedUniqueValues<
  TFeatures extends TableFeatures,
  TData extends RowData,
>(table: Table_Internal<TFeatures, TData>): Map<unknown, number> {
  if (!table._rowModels.globalFacetedUniqueValues) {
    table._rowModels.globalFacetedUniqueValues =
      facetedFactory<TFeatures, TData, Map<unknown, number>>(table, 'facetedUniqueValues')?.(
        table,
        '__global__',
      ) ?? createStableEmptyMapFn()
  }

  const facetedUniqueValuesFn = table._rowModels.globalFacetedUniqueValues
  return facetedUniqueValuesFn()
}

/** Reads a faceting factory from the `features` option, typed for this table. */
function facetedFactory<TFeatures extends TableFeatures, TData extends RowData, TResult>(
  table: Table_Internal<TFeatures, TData>,
  key: 'facetedMinMaxValues' | 'facetedRowModel' | 'facetedUniqueValues',
): FacetedFactory<TFeatures, TData, TResult> | undefined {
  return table.options.features[key] as FacetedFactory<TFeatures, TData, TResult> | undefined
}
