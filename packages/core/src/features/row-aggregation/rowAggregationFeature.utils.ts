// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/features/row-aggregation/rowAggregationFeature.utils.ts @ 9.3.1.
import { isDevelopingApp } from '@embroider/macros'
import { hasOwn, makeObjectMap } from '../../utils.ts'
import { valuesAggregationFn } from '../column-pivoting/valuesAggregation.ts'
import type { Cell } from '../../types/Cell.ts'
import type { Column, Column_Internal } from '../../types/Column.ts'
import type { Row } from '../../types/Row.ts'
import type { Table } from '../../types/Table.ts'
import type { TableFeatures } from '../../types/TableFeatures.ts'
import type { CellData, RowData } from '../../types/type-utils.ts'
import type {
  AggregationContext,
  AggregationFnDef,
  AggregationFnRef,
  AggregationValueContext,
  AggregationValueOptions,
  AggregationValueResult,
  ColumnAggregationValue,
  ResolvedAggregationFn,
} from './rowAggregationFeature.types.ts'

interface AggregationCacheEntry {
  aggregationFnOption: unknown
  dependency: unknown
  maxDepth: number
  registry: unknown
  value: unknown
}

/** Per-column instance caches of this feature. They are not state. */
interface AggregationColumnCaches {
  _aggregationValueCache?: AggregationCacheEntry
  _resolvedAggregationFnsCache?: unknown
}

/** The grouping column of a synthetic grouped row (column grouping instance data). */
function groupingColumnIdOf(row: object): string | undefined {
  return (row as { groupingColumnId?: string }).groupingColumnId
}

interface ResolvedAggregationFnsCacheEntry<TFeatures extends TableFeatures, TData extends RowData> {
  coreRowModel: unknown
  option: unknown
  registry: unknown
  value: ReadonlyArray<ResolvedAggregationFn<TFeatures, TData>>
}

// The predicate names the definition type. `Extract<T, { aggregate: unknown }>` does not
// resolve when an augmented `AggregationFns` makes the key union a deferred conditional type.
function isAggregationFnDef<TFeatures extends TableFeatures, TData extends RowData>(
  value: AggregationFnRef<TFeatures, TData, unknown, unknown>,
): value is AggregationFnDef<TFeatures, TData, unknown, unknown> {
  return !!value && typeof value === 'object' && 'aggregate' in value
}

function isAggregationFnDescriptor<T>(
  value: T,
): value is Extract<T, { aggregationFn: unknown; id: string }> {
  return !!value && typeof value === 'object' && 'id' in value && 'aggregationFn' in value
}

function resolveMaxAggregationDepth(maxDepth: number | undefined) {
  return maxDepth === undefined || Number.isNaN(maxDepth) ? 0 : Math.max(0, Math.floor(maxDepth))
}

function collectNormalizedAggregationRow<TFeatures extends TableFeatures, TData extends RowData>(
  row: Row<TFeatures, TData>,
  depth: number,
  maxDepth: number,
  seen: Set<string>,
  result: Array<Row<TFeatures, TData>>,
): void {
  if (row.subRows.length && depth < maxDepth) {
    for (let i = 0; i < row.subRows.length; i++) {
      collectNormalizedAggregationRow(row.subRows[i]!, depth + 1, maxDepth, seen, result)
    }
    return
  }

  if (!seen.has(row.id)) {
    seen.add(row.id)
    result.push(row)
  }
}

function collectUniqueAggregationRow<TFeatures extends TableFeatures, TData extends RowData>(
  row: Row<TFeatures, TData>,
  depth: number,
  maxDepth: number,
  result: Array<Row<TFeatures, TData>>,
): void {
  if (row.subRows.length && depth < maxDepth) {
    for (let i = 0; i < row.subRows.length; i++) {
      collectUniqueAggregationRow(row.subRows[i]!, depth + 1, maxDepth, result)
    }
    return
  }

  result.push(row)
}

/**
 * Selects unique rows at a maximum relative depth in encounter order.
 * Branches that end before the requested depth contribute their deepest row.
 */
export function normalizeAggregationRows<TFeatures extends TableFeatures, TData extends RowData>(
  rows: ReadonlyArray<Row<TFeatures, TData>>,
  maxDepth = 0,
): Array<Row<TFeatures, TData>> {
  const result: Array<Row<TFeatures, TData>> = []
  const seen = new Set<string>()
  const normalizedMaxDepth = resolveMaxAggregationDepth(maxDepth)

  for (let i = 0; i < rows.length; i++) {
    collectNormalizedAggregationRow(rows[i]!, 0, normalizedMaxDepth, seen, result)
  }

  return result
}

/**
 * Frontier selection for rows that are distinct nodes of a single row tree —
 * the row models the table builds itself. Skips `normalizeAggregationRows`'
 * duplicate-id guard (disjoint subtrees cannot revisit a row) and returns
 * `rows` unchanged when no row descends, so the default `maxDepth: 0` case
 * costs nothing per aggregation.
 */
export function normalizeUniqueAggregationRows<
  TFeatures extends TableFeatures,
  TData extends RowData,
>(rows: ReadonlyArray<Row<TFeatures, TData>>, maxDepth = 0): ReadonlyArray<Row<TFeatures, TData>> {
  const normalizedMaxDepth = resolveMaxAggregationDepth(maxDepth)

  let needsDescent = false
  if (normalizedMaxDepth > 0) {
    for (let i = 0; i < rows.length; i++) {
      if (rows[i]!.subRows.length) {
        needsDescent = true
        break
      }
    }
  }
  if (!needsDescent) return rows

  const result: Array<Row<TFeatures, TData>> = []

  for (let i = 0; i < rows.length; i++) {
    collectUniqueAggregationRow(rows[i]!, 0, normalizedMaxDepth, result)
  }

  return result
}

function getAutoAggregationFnName(value: unknown): 'extent' | 'sum' | undefined {
  if (typeof value === 'number') {
    return 'sum'
  }

  if (value instanceof Date && !Number.isNaN(value.getTime())) {
    return 'extent'
  }

  return undefined
}

/** Resolves the `sum` or `extent` definition inferred from the first core row. */
export function column_getAutoAggregationFn<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
>(column: Column_Internal<TFeatures, TData, TValue>) {
  const value = column.table.getCoreRowModel().flatRows[0]?.getValue(column.id)

  const name = getAutoAggregationFnName(value)
  if (!name) return undefined

  const aggregationFn = column.table._rowModelFns.aggregationFns?.[name]

  if (isDevelopingApp() && !aggregationFn) {
    console.warn(`aggregationFn '${name}' (auto) for column '${column.id}' is not registered`)
  }

  return aggregationFn
}

/** Lattice: the Values zone aggregate (`columnPivoting.values`) wins over the column def. */
function aggregationOption<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData,
>(column: Column_Internal<TFeatures, TData, TValue>) {
  return valuesAggregationFn(column) ?? column.columnDef.aggregationFn
}

function resolveAggregationFn<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData,
>(
  column: Column_Internal<TFeatures, TData, TValue>,
  ref: AggregationFnRef<TFeatures, TData, unknown, unknown>,
): AggregationFnDef<TFeatures, TData, unknown, unknown> | undefined {
  if (isAggregationFnDef(ref)) return ref
  if (ref === 'auto') return column_getAutoAggregationFn(column)

  const aggregationFn = column.table._rowModelFns.aggregationFns?.[ref as string]
  if (isDevelopingApp() && !aggregationFn) {
    console.warn(`aggregationFn '${String(ref)}' for column '${column.id}' is not registered`)
  }
  return aggregationFn
}

/** Resolves and validates a column's scalar or multiple aggregation option. */
export function column_getAggregationFns<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
>(
  column: Column_Internal<TFeatures, TData, TValue>,
): ReadonlyArray<ResolvedAggregationFn<TFeatures, TData>> {
  const option = aggregationOption(column)
  const registry = column.table._rowModelFns.aggregationFns
  const coreRowModel = column.table.getCoreRowModel()
  const previous = (column as typeof column & AggregationColumnCaches)
    ._resolvedAggregationFnsCache as ResolvedAggregationFnsCacheEntry<TFeatures, TData> | undefined

  if (
    previous &&
    previous.option === option &&
    previous.registry === registry &&
    previous.coreRowModel === coreRowModel
  ) {
    return previous.value
  }

  const finish = (value: ReadonlyArray<ResolvedAggregationFn<TFeatures, TData>>) => {
    ;(column as typeof column & AggregationColumnCaches)._resolvedAggregationFnsCache = {
      coreRowModel,
      option,
      registry,
      value,
    } satisfies ResolvedAggregationFnsCacheEntry<TFeatures, TData>
    return value
  }

  if (option == null) return finish([])

  if (!Array.isArray(option)) {
    return finish([
      {
        aggregationFn: resolveAggregationFn(
          column,
          option as AggregationFnRef<TFeatures, TData, unknown, unknown>,
        ),
        id: typeof option === 'string' ? option : undefined,
      },
    ])
  }

  const ids = makeObjectMap<number>()
  for (let i = 0; i < option.length; i++) {
    const item = option[i]
    const id =
      typeof item === 'string' ? item : isAggregationFnDescriptor(item) ? item.id : undefined
    if (id !== undefined) ids[id] = (ids[id] ?? 0) + 1
  }

  const resolved: Array<ResolvedAggregationFn<TFeatures, TData>> = []

  for (let i = 0; i < option.length; i++) {
    const item = option[i]
    const id =
      typeof item === 'string' ? item : isAggregationFnDescriptor(item) ? item.id : undefined

    if (id === undefined) {
      if (isDevelopingApp()) {
        console.warn(`aggregationFn at index ${i} for column '${column.id}' needs a stable id`)
      }
      resolved.push({ aggregationFn: undefined, id: undefined })
      continue
    }

    if (ids[id]! > 1) {
      if (isDevelopingApp()) {
        console.warn(`aggregationFn id '${id}' for column '${column.id}' is duplicated`)
      }
      resolved.push({ aggregationFn: undefined, id })
      continue
    }

    const ref = isAggregationFnDescriptor(item) ? item.aggregationFn : item
    resolved.push({
      aggregationFn: resolveAggregationFn(column, ref),
      id,
    })
  }

  return finish(resolved)
}

function getSubRowResult(subRowValue: unknown, isMultiple: boolean, id: string | undefined) {
  if (!isMultiple) return subRowValue
  if (!id || !subRowValue || typeof subRowValue !== 'object') return undefined
  return hasOwn(subRowValue, id) ? (subRowValue as Record<string, unknown>)[id] : undefined
}

/** Executes every configured aggregation over a depth-selected row frontier. */
export function aggregateColumnValue<TFeatures extends TableFeatures, TData extends RowData>(args: {
  maxDepth?: number
  subRows?: ReadonlyArray<Row<TFeatures, TData>>
  column: Column<TFeatures, TData, unknown>
  groupingRow?: Row<TFeatures, TData>
  rows: ReadonlyArray<Row<TFeatures, TData>>
  /**
   * Marks `rows` as distinct nodes of a single row tree (rows the table's own
   * row models produced), enabling frontier selection without the
   * duplicate-id guard. Caller-supplied row arrays must omit this.
   */
  uniqueRows?: boolean
}): unknown {
  const { subRows, column, groupingRow, rows, uniqueRows } = args
  const internalColumn = column as Column_Internal<TFeatures, TData, unknown>
  const maxDepth = resolveMaxAggregationDepth(
    args.maxDepth ?? internalColumn.columnDef.maxAggregationDepth,
  )
  const aggregationRows = uniqueRows
    ? normalizeUniqueAggregationRows(rows, maxDepth)
    : normalizeAggregationRows(rows, maxDepth)
  const entries = column_getAggregationFns(internalColumn)
  const isMultiple = Array.isArray(aggregationOption(internalColumn))
  const canMerge =
    !!subRows?.length &&
    subRows.every(row => !!groupingColumnIdOf(row) && groupingColumnIdOf(row) !== column.id)

  const getValue = (row: Row<TFeatures, TData>) => row.getValue(column.id)

  const execute = (entry: ResolvedAggregationFn<TFeatures, TData>) => {
    const definition = entry.aggregationFn
    if (!definition) return undefined

    const context: AggregationContext<TFeatures, TData, unknown> = {
      ...(subRows ? { subRows } : {}),
      column,
      columnId: column.id,
      getValue,
      ...(groupingRow ? { groupingRow } : {}),
      maxDepth,
      rows: aggregationRows,
      table: column.table as unknown as Table<TFeatures, TData>,
    }

    if (canMerge && definition.merge) {
      return definition.merge({
        ...context,
        subRowResults: subRows.map(row =>
          getSubRowResult(row.getValue(column.id), isMultiple, entry.id),
        ),
        subRows,
      })
    }

    return definition.aggregate(context)
  }

  if (!isMultiple) {
    return entries[0] ? execute(entries[0]) : undefined
  }

  const result = makeObjectMap<unknown>()
  for (let i = 0; i < entries.length; i++) {
    const entry = entries[i]!
    if (entry.id !== undefined) {
      result[entry.id] = execute(entry)
    }
  }
  return result
}

/** Implements `column.getAggregationValue(options?)` and its default cache. */
export function column_getAggregationValue<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
>(
  column: Column_Internal<TFeatures, TData, TValue>,
  options?: AggregationValueOptions<TFeatures, TData>,
): ColumnAggregationValue<TFeatures> {
  const rows = options?.rows
  const resolvedMaxDepth = resolveMaxAggregationDepth(
    options?.maxDepth ?? column.columnDef.maxAggregationDepth,
  )
  // `ValueMember` stays deferred for a generic `TValue`. Only `AnyValue` selects the erased
  // callback, and `table_getAllColumns` gives `unknown` for that def.
  const getAggregationValue = column.columnDef.getAggregationValue as
    | ((
        context: AggregationValueContext<TFeatures, TData, TValue>,
      ) => AggregationValueResult | undefined)
    | undefined
  const providedResult = getAggregationValue?.({
    column: column as unknown as Column<TFeatures, TData, TValue>,
    maxDepth: resolvedMaxDepth,
    rows,
    table: column.table as unknown as Table<TFeatures, TData>,
  })

  if (providedResult) return providedResult.value as ColumnAggregationValue<TFeatures>
  if (column.table.options.manualAggregation) return undefined

  if (rows !== undefined) {
    return aggregateColumnValue({
      column: column as unknown as Column<TFeatures, TData, unknown>,
      maxDepth: resolvedMaxDepth,
      rows,
    }) as ColumnAggregationValue<TFeatures>
  }

  const model = column.table.getPreGroupedRowModel()
  const previous = (column as typeof column & AggregationColumnCaches)._aggregationValueCache
  const registry = column.table._rowModelFns.aggregationFns
  const aggregationFnOption = aggregationOption(column)

  if (
    previous &&
    previous.dependency === model &&
    previous.maxDepth === resolvedMaxDepth &&
    previous.registry === registry &&
    previous.aggregationFnOption === aggregationFnOption
  ) {
    return previous.value as ColumnAggregationValue<TFeatures>
  }

  const value = aggregateColumnValue({
    column: column as unknown as Column<TFeatures, TData, unknown>,
    maxDepth: resolvedMaxDepth,
    rows: model.rows,
    uniqueRows: true,
  })
  ;(column as typeof column & AggregationColumnCaches)._aggregationValueCache = {
    aggregationFnOption,
    dependency: model,
    maxDepth: resolvedMaxDepth,
    registry,
    value,
  } satisfies AggregationCacheEntry
  return value as ColumnAggregationValue<TFeatures>
}

/** Implements `cell.getIsAggregated()` for synthetic grouped rows. */
export function cell_getIsAggregated<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
>(cell: Cell<TFeatures, TData, TValue>) {
  const groupingColumnId = groupingColumnIdOf(cell.row)
  if (!groupingColumnId || groupingColumnId === cell.column.id) return false

  const grouping = cell.column.table.atoms.grouping?.get?.() as Array<string> | undefined
  if (grouping?.includes(cell.column.id)) return false

  return column_getAggregationFns(cell.column).some(entry => !!entry.aggregationFn)
}

/** Formats the default scalar or keyed aggregated-cell representation. */
export function formatAggregatedCellValue(value: unknown, option: unknown): string | null {
  if (value == null) return null

  if (Array.isArray(option) && typeof value === 'object') {
    const entries = Object.keys(value)
    return entries
      .map(key => `${key}: ${String((value as Record<string, unknown>)[key])}`)
      .join(', ')
  }

  return String(value)
}
