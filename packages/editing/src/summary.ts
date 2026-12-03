// The status bar data of the cell ranges (plan section 7). It reads the engine cell selection,
// so a template or a getter that calls it renders again when the ranges change.
import is from '@sindresorhus/is'

export interface RangeSummary {
  /** The number of selected cells. */
  count: number
  /** The number of selected cells with a number value. */
  numericCount: number
  /** The sum of the numbers. */
  sum: number
  /** The average of the numbers, or null when there is no number. */
  average: number | null
}

/** The count of the selected cells, and the sum and average of their numbers. */
export function rangeSummary(table: {
  getSelectedCellRangesData(): ReadonlyArray<ReadonlyArray<readonly unknown[]>>
}): RangeSummary {
  const values = table.getSelectedCellRangesData().flat(2)
  const numbers = values.filter(
    (value): value is number => is.number(value) && !Number.isNaN(value),
  )
  const sum = numbers.reduce((total, n) => total + n, 0)
  return {
    count: values.length,
    numericCount: numbers.length,
    sum,
    average: numbers.length > 0 ? sum / numbers.length : null,
  }
}
