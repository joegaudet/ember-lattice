import is from '@sindresorhus/is'
import type { ExportCell, ExportSheet } from './sheet'

export interface CsvOptions {
  /** Default `,`. */
  delimiter?: string
  /** Put a UTF-8 byte order mark first, for Excel. Default false. */
  bom?: boolean
  /** Default `\r\n` (RFC 4180). */
  eol?: string
  /**
   * Put `'` before text that starts with `=`, `+`, `-`, `@`, a tab or a CR, so that a
   * spreadsheet does not run it as a formula (CSV injection). Real numbers stay as they are.
   * Default true.
   */
  safe?: boolean
}

const FORMULA_START = /^[=+\-@\t\r]/

/** Writes the sheet as CSV text: header groups, the header, the rows and the totals row. */
export function toCsv(sheet: ExportSheet, options: CsvOptions = {}): string {
  const { delimiter = ',', bom = false, eol = '\r\n', safe = true } = options
  const quote = (text: string) =>
    text.includes(delimiter) || /["\r\n]/.test(text) ? `"${text.replaceAll('"', '""')}"` : text
  const guard = (text: string) => (safe && FORMULA_START.test(text) ? `'${text}` : text)
  const textOf = (cell: ExportCell) => (is.number(cell.value) ? cell.text : guard(cell.text))
  const line = (texts: string[]) => texts.map(quote).join(delimiter) + eol

  const width = sheet.columns.length
  const groupLines = sheet.headerGroups.map(groups => {
    const texts = Array<string>(width).fill('')
    for (const group of groups) texts[group.start] = guard(group.label)
    return line(texts)
  })
  const header = line(sheet.columns.map(column => guard(column.header)))
  const rows = sheet.rows.map(row => line(row.cells.map(textOf)))
  const totals = sheet.totals ? [line(sheet.totals.map(textOf))] : []
  return (bom ? '\uFEFF' : '') + [...groupLines, header, ...rows, ...totals].join('')
}
