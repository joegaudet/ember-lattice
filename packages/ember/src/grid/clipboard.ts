// The clipboard text of a cell range (plan section 7): TSV for spreadsheets and text editors, and
// an HTML table for rich editors.
import type { GridRange } from './types.ts'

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
