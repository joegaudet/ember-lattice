// The clipboard text of a cell range (plan section 7): TSV for spreadsheets and text editors, and
// an HTML table for rich editors.
import type { CopyRefusal, GridRange } from './types.ts'

/** A cell with a tab, a line end or a quote gets quotes, as spreadsheets write it. */
const quote = (text: string) => (/[\t\n\r"]/.test(text) ? `"${text.replaceAll('"', '""')}"` : text)

export const toTsv = (rows: ReadonlyArray<readonly string[]>) =>
  rows.map(row => row.map(quote).join('\t')).join('\n')

const escapeHtml = (text: string) => text.replace(/[&<>"]/g, c => `&#${c.charCodeAt(0)};`)

export const toHtml = (rows: ReadonlyArray<readonly string[]>) =>
  `<table>${rows
    .map(row => `<tr>${row.map(cell => `<td>${escapeHtml(cell)}</td>`).join('')}</tr>`)
    .join('')}</table>`

export const inRange = (range: GridRange, row: number, col: number) =>
  row >= range.minRowIndex &&
  row <= range.maxRowIndex &&
  col >= range.minColumnIndex &&
  col <= range.maxColumnIndex

/** The number of rows in a TSV text: line ends outside quotes; a last line end adds no row. */
export function tsvRowCount(text: string): number {
  let rows = 1
  let quoted = false
  for (let i = 0; i < text.length; i++) {
    const c = text[i]
    if (c === '"') quoted = !quoted
    else if (c === '\n' && !quoted && i < text.length - 1) rows++
  }
  return text === '' ? 0 : rows
}

/** The load state of a row, for `planCopy`. */
export type CopyRowState = 'loaded' | 'failed' | 'notLoaded'

export interface CopyPlanOptions {
  /** The most cells that a copy can have (`@copyLimit`). */
  limit: number
  /** `'join'`: many ranges copy one after the other (1.0). `'refuse'`: see `manyRanges`. */
  manyRanges: 'join' | 'refuse'
  /** The load state of the row at a 0-based display index. */
  rowState: (row: number) => CopyRowState
  /** The text of the cell at 0-based display indexes. */
  text: (row: number, col: number) => string
}

/** The text of each range, row by row, or the reason of a refusal (ADR 0028). */
export type CopyPlan = { blocks: string[][][] } | { refused: CopyRefusal }

const sameRows = (a: GridRange, b: GridRange) =>
  a.minRowIndex === b.minRowIndex && a.maxRowIndex === b.maxRowIndex
const sameColumns = (a: GridRange, b: GridRange) =>
  a.minColumnIndex === b.minColumnIndex && a.maxColumnIndex === b.maxColumnIndex

/**
 * The copy of Ctrl+C, Ctrl+X and the menu Copy (ADR 0028). The checks run from the cheapest to
 * the most expensive: `manyRanges`, `tooLarge`, `failed`, `notLoaded`. The text is read only
 * when all checks pass.
 */
export function planCopy(ranges: ReadonlyArray<GridRange>, options: CopyPlanOptions): CopyPlan {
  const first = ranges[0]
  if (
    options.manyRanges === 'refuse' &&
    first &&
    !ranges.every(r => sameRows(r, first)) &&
    !ranges.every(r => sameColumns(r, first))
  ) {
    return { refused: 'manyRanges' }
  }
  let cells = 0
  for (const r of ranges) {
    cells += (r.maxRowIndex - r.minRowIndex + 1) * (r.maxColumnIndex - r.minColumnIndex + 1)
  }
  if (cells > options.limit) return { refused: 'tooLarge' }
  let notLoaded = false
  for (const r of ranges) {
    for (let row = r.minRowIndex; row <= r.maxRowIndex; row++) {
      const state = options.rowState(row)
      if (state === 'failed') return { refused: 'failed' }
      if (state === 'notLoaded') notLoaded = true
    }
  }
  if (notLoaded) return { refused: 'notLoaded' }
  const blocks = ranges.map(r => {
    const rows: string[][] = []
    for (let row = r.minRowIndex; row <= r.maxRowIndex; row++) {
      const cells: string[] = []
      for (let col = r.minColumnIndex; col <= r.maxColumnIndex; col++) {
        cells.push(options.text(row, col))
      }
      rows.push(cells)
    }
    return rows
  })
  return { blocks }
}
