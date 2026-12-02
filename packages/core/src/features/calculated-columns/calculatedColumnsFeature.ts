// Lattice: calculated columns (ADR 0019). Not ported.
import { hasOwn } from '../../utils.ts'
import { compileExpression, evaluateExpression, ExpressionError } from './expression.ts'
import type { TableFeature } from '../../types/TableFeatures.ts'

export interface ColumnDef_CalculatedColumns {
  /**
   * Lattice: a formula over other columns, such as `price * qty` or `IF(qty > 3, "bulk", "")`.
   * It has numbers, text in double quotes, column ids (`[id with spaces]`), `+ - * /`,
   * comparisons, parentheses and the functions IF, ROUND, ABS, MIN, MAX and CONCAT. The column
   * needs an `id`. Errors (`#DIV/0!`, `#REF!`, `#CYCLE!` and others) are `ExpressionError` values.
   */
  expression?: string
}

/** The calculated columns under evaluation now, to find a cycle. */
const active = new Set<object>()

/**
 * Feature that gives a column with `expression` an accessor. The expression is parsed once, when
 * the column is made. A ref reads the other column's accessor for the same row, so a calculated
 * column can use another one.
 */
export const calculatedColumnsFeature: TableFeature = {
  initColumnInstanceData: column => {
    const text = (column.columnDef as ColumnDef_CalculatedColumns).expression
    if (text === undefined) return
    const compiled = compileExpression(text)
    const byId = () => column.table.getAllFlatColumnsById()
    // An expression value has no static type: the column's `TValue` is erased here.
    const target = column as { accessorFn?: (original: never, index: number) => unknown }
    target.accessorFn = (original, index) => {
      if (compiled instanceof ExpressionError) return compiled
      if (active.has(column)) return new ExpressionError('#CYCLE!')
      active.add(column)
      try {
        return evaluateExpression(compiled, ref => {
          const columns = byId()
          const accessor = hasOwn(columns, ref) ? columns[ref]?.accessorFn : undefined
          return accessor ? accessor(original, index) : new ExpressionError('#REF!', ref)
        })
      } finally {
        active.delete(column)
      }
    }
  },
}
