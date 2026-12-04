// A copy that cannot be wrong (ADR 0028). Ctrl+C and the menu Copy check the ranges with
// `copyRefusal` before they read a cell. A copy is complete, or it is refused with a reason.

/** A range of 0-based display indexes. `CopyRange` of the grid fits it. */
interface CopyRange {
  minRowIndex: number
  maxRowIndex: number
  minColumnIndex: number
  maxColumnIndex: number
}

/**
 * Why the grid refused a copy:
 * - `notLoaded`: a row in a range is not loaded (`GridRowModel.rowAt` gives undefined).
 * - `failed`: the load of a row in a range failed (`GridRowModel.failedAt`).
 * - `tooLarge`: the ranges have more cells than `@copyLimit`.
 * - `manyRanges`: the ranges do not share the same rows or the same columns. Only with
 *   `@refuseManyRanges`.
 */
export type CopyRefusal = 'notLoaded' | 'failed' | 'tooLarge' | 'manyRanges'

/** The default `@copyLimit`, in cells (open question 12). */
export const DEFAULT_COPY_LIMIT = 100_000

export interface CopyCheck {
  ranges: ReadonlyArray<CopyRange>
  /** The most cells that one copy can have. */
  limit: number
  /** True: ranges that do not share the same rows or the same columns are refused. */
  refuseManyRanges: boolean
  /** Omit both for client rows, which are always loaded. */
  isLoaded?: (index: number) => boolean
  isFailed?: (index: number) => boolean
}

export const cellCount = (range: CopyRange) =>
  (range.maxRowIndex - range.minRowIndex + 1) * (range.maxColumnIndex - range.minColumnIndex + 1)

const same = (ranges: ReadonlyArray<CopyRange>, min: keyof CopyRange, max: keyof CopyRange) =>
  ranges.every(r => r[min] === ranges[0]?.[min] && r[max] === ranges[0]?.[max])

/** True when some row of a range matches, each row read one time. */
function someRow(ranges: ReadonlyArray<CopyRange>, match: (index: number) => boolean) {
  const seen = new Set<number>()
  for (const range of ranges) {
    for (let i = range.minRowIndex; i <= range.maxRowIndex; i++) {
      if (seen.has(i)) continue
      seen.add(i)
      if (match(i)) return true
    }
  }
  return false
}

/**
 * The reason to refuse a copy of the ranges, or null when the copy can go on. The cheapest check
 * runs first: `manyRanges`, `tooLarge`, `failed`, then `notLoaded`. The row checks run only when
 * the size is in the limit, so they read at most `limit` rows.
 */
export function copyRefusal(check: CopyCheck): CopyRefusal | null {
  const { ranges } = check
  if (
    check.refuseManyRanges &&
    ranges.length > 1 &&
    !same(ranges, 'minRowIndex', 'maxRowIndex') &&
    !same(ranges, 'minColumnIndex', 'maxColumnIndex')
  ) {
    return 'manyRanges'
  }
  let cells = 0
  for (const range of ranges) cells += cellCount(range)
  if (cells > check.limit) return 'tooLarge'
  const { isFailed, isLoaded } = check
  if (isFailed && someRow(ranges, isFailed)) return 'failed'
  if (isLoaded && someRow(ranges, i => !isLoaded(i))) return 'notLoaded'
  return null
}
