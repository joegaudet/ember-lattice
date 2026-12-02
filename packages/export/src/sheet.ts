// The input of every writer: a plain model of the grid, with no Ember and no table in it.

/** The value of a cell. A `Date` and a `number` become real typed cells in XLSX. */
export type CellValue = string | number | boolean | Date | null

export interface ExportCell {
  value: CellValue
  /** The text that the grid shows for the value. */
  text: string
}

export interface ExportColumn {
  id: string
  header: string
  /** The width in CSS pixels. */
  width: number
}

/** A header group cell over `span` leaf columns, from leaf column `start` (0-based). */
export interface ExportHeaderCell {
  label: string
  start: number
  span: number
}

export interface ExportRow {
  id: string
  /** The 0-based group depth of the row. */
  level: number
  /** True for a group row (a row that holds the aggregates of its sub-rows). */
  group: boolean
  cells: ExportCell[]
}

export interface ExportSheet {
  /** The leaf columns, in display order. */
  columns: ExportColumn[]
  /** The header group rows above the leaf header row, top row first. */
  headerGroups: ExportHeaderCell[][]
  /** The rows, in display order. */
  rows: ExportRow[]
  /** The totals row: one cell for each column. */
  totals?: ExportCell[]
}
