// The find model: it searches the text of every visible cell in the row model, and keeps the
// current match. The Grid shows a match with `data-find-match` on the cell (a Grid hook).
import { tracked } from '@glimmer/tracking'
import type { UiTable } from '../types.ts'

export interface FindMatch {
  rowId: string
  columnId: string
}

export class FindModel {
  @tracked private _query = ''
  @tracked private _index = 0

  private readonly table: UiTable

  constructor(table: UiTable) {
    this.table = table
  }

  get query() {
    return this._query
  }

  set query(value: string) {
    this._query = value
    this._index = 0
  }

  /** The matches in row order, then in column order. */
  get matches(): FindMatch[] {
    const q = this._query.trim().toLowerCase()
    if (!q) return []
    const columns = this.table
      .getAllLeafColumns()
      .filter(c => c.getIsVisible?.() ?? true)
      .map(c => c.id)
    const out: FindMatch[] = []
    for (const row of this.table.getRowModel().rows) {
      for (const columnId of columns) {
        const text = String(row.getValue(columnId) ?? '').toLowerCase()
        if (text.includes(q)) out.push({ rowId: row.id, columnId })
      }
    }
    return out
  }

  get count() {
    return this.matches.length
  }

  /** The 1-based number of the current match, or 0. */
  get position() {
    return this.count ? this._index + 1 : 0
  }

  get current(): FindMatch | undefined {
    return this.matches[this._index]
  }

  next() {
    if (this.count) this._index = (this._index + 1) % this.count
  }

  previous() {
    if (this.count) this._index = (this._index - 1 + this.count) % this.count
  }

  /** The value of `data-find-match` for a cell: `current`, `match`, or none. */
  matchAt(rowId: string, columnId: string): 'current' | 'match' | undefined {
    const current = this.current
    if (current?.rowId === rowId && current.columnId === columnId) return 'current'
    return this.matches.some(m => m.rowId === rowId && m.columnId === columnId)
      ? 'match'
      : undefined
  }
}
