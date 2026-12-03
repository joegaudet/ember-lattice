// DOM helpers for the play functions of the grid stories.
import { query } from '../play.ts'

/** The header cell of a column. */
export const headerCell = (root: HTMLElement, id: string) =>
  query(root, `.lt-header-cell[data-column-id="${id}"]`)

/** The body cell at an `aria-rowindex` and an `aria-colindex`. */
export const bodyCell = (root: HTMLElement, ariaRow: number, ariaCol: number) =>
  query(root, `.lt-body .lt-row[aria-rowindex="${ariaRow}"] > [aria-colindex="${ariaCol}"]`)

/** The column IDs of the header cells in a header row, in the DOM order. */
export const headerIds = (root: HTMLElement, row = '.lt-header-row:last-child') =>
  Array.from(root.querySelectorAll(`${row} .lt-header-cell`)).map(
    el => el.getAttribute('data-column-id') ?? '',
  )

/** The text of the first body row in a column. */
export const firstText = (root: HTMLElement, id: string) =>
  root
    .querySelector(`.lt-body .lt-row[aria-rowindex="2"] [data-column-id="${id}"]`)
    ?.textContent?.trim()

/** The `aria-sort` of a header, `none` when it has none. */
export const sortOf = (root: HTMLElement, id: string) =>
  headerCell(root, id).getAttribute('aria-sort') ?? 'none'

/** The active cell from DOM focus, as `row:col` with the aria indexes. */
export const activePosition = () => {
  const el = document.activeElement
  const row = el?.closest('[role="row"]')?.getAttribute('aria-rowindex')
  return `${row ?? '?'}:${el?.getAttribute('aria-colindex') ?? '?'}`
}

/** The number of elements in `root` that are tab stops. */
export const tabStops = (root: HTMLElement) => root.querySelectorAll('[tabindex="0"]').length

/** Throws when `actual` is not `expected`. */
export function expectEqual<T>(actual: T, expected: T, label: string): void {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`${label}: expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`)
  }
}

/** Throws when `ok` is false. */
export function expectTrue(ok: boolean, label: string): void {
  if (!ok) throw new Error(label)
}
