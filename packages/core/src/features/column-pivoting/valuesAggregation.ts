// Lattice: the Values zone aggregate of a group row (ADR 0019). Not ported.
import { aggregate } from './pivot.ts'
import type { ColumnPivotingState, PivotAggregateFn } from './columnPivotingFeature.types.ts'
import type { AggregationFnDef } from '../row-aggregation/rowAggregationFeature.types.ts'

// One definition for each function, so the resolve cache of the column sees the same option.
const defs = new Map<PivotAggregateFn, AggregationFnDef>()

function defOf(fn: PivotAggregateFn): AggregationFnDef {
  let def = defs.get(fn)
  if (!def) {
    def = { aggregate: context => aggregate({ column: context.columnId, fn }, context.rows) }
    defs.set(fn, def)
  }
  return def
}

/** An exact sum of a column type (`meta.columnType.sum` of `@ember-lattice/column-types`). */
type TypeSum = (values: readonly unknown[]) => unknown

// One definition for each sum function, for the same reason as `defs`.
const sumDefs = new WeakMap<TypeSum, AggregationFnDef>()

function sumDefOf(sum: TypeSum): AggregationFnDef {
  let def = sumDefs.get(sum)
  if (!def) {
    def = { aggregate: context => sum(context.rows.map(r => r.getValue(context.columnId))) }
    sumDefs.set(sum, def)
  }
  return def
}

/**
 * The aggregation of a column from the `columnPivoting` values (the Values zone), or `undefined`
 * when the values do not have the column. It has the protocol semantics, the same as the pivot.
 * A `sum` of a typed column with an exact sum (money, decimal) uses that sum. The first value of
 * the column wins.
 */
export function valuesAggregationFn(column: {
  id: string
  columnDef: { meta?: { columnType?: { sum?: TypeSum } } }
  table: { atoms: { columnPivoting?: { get(): ColumnPivotingState | undefined } } }
}) {
  const value = column.table.atoms.columnPivoting?.get()?.values.find(v => v.column === column.id)
  if (!value) return undefined
  const sum = column.columnDef.meta?.columnType?.sum
  return value.fn === 'sum' && sum ? sumDefOf(sum) : defOf(value.fn)
}
