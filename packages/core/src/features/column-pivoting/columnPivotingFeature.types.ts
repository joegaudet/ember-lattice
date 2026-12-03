// Lattice: the pivot feature (ADR 0019). Not ported.
import type { OnChangeFn, Updater } from '../../types/type-utils.ts'

/** The aggregate functions of a pivot value. They are the aggregate functions of the protocol. */
export type PivotAggregateFn = 'sum' | 'avg' | 'min' | 'max' | 'count' | 'first' | 'last'

/**
 * "Show values as": a pivot cell shows its value as a fraction of a total. The total is the same
 * aggregate over all rows (grand total), over the rows of its row (row total), or over the rows
 * of its pivot column (column total). A cell with no number, or a total of zero, shows `null`.
 */
export type ShowValuesAs = 'percentOfGrandTotal' | 'percentOfRowTotal' | 'percentOfColumnTotal'

/** One value of a pivot: a column and an aggregate function, as a protocol `Aggregate`. */
export interface PivotValue {
  column: string
  fn: PivotAggregateFn
  /** The output key of the value. Default `fn(column)`, for example `sum(sales)`. */
  as?: string
  showAs?: ShowValuesAs
}

export interface ColumnPivotingState {
  /** Pivot mode. When it is off, `getPivotResult()` gives `undefined`. */
  enabled: boolean
  /** The pivot columns: each distinct tuple of their values makes a group of result columns. */
  by: string[]
  /** The values: one result column for each value under each pivot key. */
  values: PivotValue[]
}

export interface TableState_ColumnPivoting {
  columnPivoting: ColumnPivotingState
}

export interface TableOptions_ColumnPivoting {
  onColumnPivotingChange?: OnChangeFn<ColumnPivotingState>
}

/** One pivot result column, the same shape as the protocol `PivotColumn`. */
export interface PivotColumn {
  /** The key of the cell in each result row: `JSON.stringify([...keys, value])`. */
  field: string
  /** The pivot key values, one for each `by` column. */
  keys: unknown[]
  /** The output key of the value. */
  value: string
}

/** A result row: the group key, `$count`, a cell for each pivot column and, below the last level, `subRows`. */
export type PivotRow = Record<string, unknown>

/** A column def for the result: a header group for each pivot key, then a leaf for each value. */
export interface PivotColumnDef {
  id: string
  header: string
  columns?: PivotColumnDef[]
  accessorFn?: (row: PivotRow) => unknown
}

export interface PivotResult {
  columns: PivotColumn[]
  rows: PivotRow[]
  columnDefs: PivotColumnDef[]
  /** The pivot cells over all rows: the column totals. */
  total: PivotRow
}

export interface Table_ColumnPivoting {
  setColumnPivoting: (updater: Updater<ColumnPivotingState>) => void
  /** Resets to `initialState.columnPivoting`. Pass `true` to reset to pivot mode off. */
  resetColumnPivoting: (defaultState?: boolean) => void
  /**
   * The client pivot: the filtered rows, grouped by the `grouping` state and pivoted by the
   * `columnPivoting` state. It gives the same rows and columns as the protocol `evaluate()` for
   * the same request. `undefined` when pivot mode is off.
   */
  getPivotResult: () => PivotResult | undefined
}
