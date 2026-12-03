// DOM helpers for the editing, sheet and chart stories.
import { center, fillIn, keyOn, query, tick, until } from '../play.ts'

/** The body cell at a 0-based data row and a column ID. */
export const cell = (root: HTMLElement, row: number, column: string) =>
  query(root, `.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)

/** The text of a body cell. */
export const text = (root: HTMLElement, row: number, column: string) =>
  cell(root, row, column).textContent?.trim() ?? ''

/** The control of the open cell editor. */
export const control = (root: HTMLElement) =>
  query<HTMLInputElement>(root, '.lt-overlay .lt-editor .fw-control')

/** True when a cell editor is open. */
export const editorOpen = (root: HTMLElement) =>
  root.querySelector('.lt-overlay .lt-editor') !== null

/** Throws when the value is not the expected value. */
export function expect(actual: unknown, expected: unknown, label: string) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`${label}: got ${JSON.stringify(actual)}, not ${JSON.stringify(expected)}`)
  }
}

/** Opens the editor on a cell with Enter, types a value and presses Enter. */
export async function editCell(root: HTMLElement, row: number, column: string, value: string) {
  const target = cell(root, row, column)
  target.focus()
  await keyOn(target, 'Enter')
  await until(() => editorOpen(root), `the editor of ${column} opens`)
  const input = control(root)
  await fillIn(input, value)
  await keyOn(input, 'Enter')
  await until(() => !editorOpen(root), `the editor of ${column} closes`)
}

/** Sends a clipboard event to the focused element, as the browser does on Ctrl+C, X or V. */
export async function clipboard(type: 'copy' | 'cut' | 'paste', text?: string) {
  const data = new DataTransfer()
  if (text !== undefined) data.setData('text/plain', text)
  const event = new ClipboardEvent(type, { clipboardData: data, bubbles: true, cancelable: true })
  ;(document.activeElement ?? document.body).dispatchEvent(event)
  await tick()
  return { data, event }
}

/** Drags the fill handle in `root` to the center of a cell. */
export async function dragFill(root: HTMLElement, to: Element) {
  const handle = query(root, '.lt-fill-handle')
  const from = handle.getBoundingClientRect()
  const at = center(to)
  const init = { bubbles: true, cancelable: true, pointerId: 1, button: 0, isPrimary: true }
  handle.dispatchEvent(
    new PointerEvent('pointerdown', { ...init, clientX: from.left, clientY: from.top }),
  )
  handle.dispatchEvent(new PointerEvent('pointermove', { ...init, clientX: at.x, clientY: at.y }))
  handle.dispatchEvent(new PointerEvent('pointerup', { ...init, clientX: at.x, clientY: at.y }))
  await tick()
}
