// The in-page actions that the harnessed `Query` API does not have: a pointer drag, a clipboard
// event, a key with modifiers, a double click. They need an in-page driver (`@harnessed-ts/ember`
// or `@harnessed-ts/dom`). The Sheet and the editing harnesses use them.
import type { BoundingBox } from '@harnessed-ts/core'
import type { Modifiers } from './grid.harness.ts'

export const PREFIX = '@ember-lattice/test-support:'

/** The document, or an error when the driver does not run in the page. */
export function pageDocument(): Document {
  if (globalThis.document === undefined) {
    throw new Error(`${PREFIX} this action needs an in-page driver (ember or dom).`)
  }
  return globalThis.document
}

/** The one element with this role and `aria-label`. */
export function byLabel(kind: string, label: string): HTMLElement {
  // shortcut: finds the element in the whole document, not in a parent scope.
  const found = [...pageDocument().querySelectorAll<HTMLElement>(`[role="${kind}"]`)].filter(
    el => el.getAttribute('aria-label') === label,
  )
  if (found.length !== 1) {
    throw new Error(`${PREFIX} expected 1 ${kind} named "${label}", found ${found.length}.`)
  }
  return found[0]!
}

/** The name of a column header: its `aria-label` (the label only), else its text. */
export function headerNameOf(header: Element): string {
  return header.getAttribute('aria-label') ?? header.textContent?.trim() ?? ''
}

/** The text of an element without its `aria-hidden` parts: the text that a reader gets. */
export function readText(el: Element): string {
  let text = ''
  for (const node of el.childNodes) {
    if (node.nodeType === Node.TEXT_NODE) text += node.textContent ?? ''
    else if (node instanceof Element && node.getAttribute('aria-hidden') !== 'true') {
      text += readText(node)
    }
  }
  return text.replace(/\s+/g, ' ').trim()
}

/** Sends `keydown` and `keyup` to an element, as the browser does for a key with modifiers. */
export function sendKey(target: Element, key: string, modifiers: Modifiers = {}): void {
  for (const type of ['keydown', 'keyup']) {
    target.dispatchEvent(
      new KeyboardEvent(type, {
        key,
        bubbles: true,
        cancelable: true,
        composed: true,
        ...modifiers,
      }),
    )
  }
}

/** Two clicks, then a `dblclick` event, as a browser sends them. */
export function sendDoubleClick(target: Element): void {
  const init = { bubbles: true, cancelable: true, composed: true }
  target.dispatchEvent(new MouseEvent('click', { ...init, detail: 1 }))
  target.dispatchEvent(new MouseEvent('click', { ...init, detail: 2 }))
  target.dispatchEvent(new MouseEvent('dblclick', { ...init, detail: 2 }))
}

/** Why a grid refused a copy (ADR 0028): the same values as `CopyRefusal` of the grid. */
export type CopyRefusalReason = 'notLoaded' | 'failed' | 'tooLarge' | 'manyRanges'

/** The clipboard data after a copy or a cut, and whether the grid handled the event. */
export interface ClipboardResult {
  text: string
  html: string
  handled: boolean
  /** The reason when the grid refused the copy (`data-lt-copy-refused` on the grid). */
  refused?: CopyRefusalReason
}

/**
 * Sends a clipboard event to the element with the focus, as the browser does on Ctrl+C, Ctrl+X
 * or Ctrl+V. For a paste, `text` is the `text/plain` data.
 */
export function sendClipboard(type: 'copy' | 'cut' | 'paste', text?: string): ClipboardResult {
  const data = new DataTransfer()
  if (text !== undefined) data.setData('text/plain', text)
  const event = new ClipboardEvent(type, { clipboardData: data, bubbles: true, cancelable: true })
  const target = pageDocument().activeElement
  if (target === null) throw new Error(`${PREFIX} no element has the focus.`)
  target.dispatchEvent(event)
  return {
    text: data.getData('text/plain'),
    html: data.getData('text/html'),
    handled: event.defaultPrevented,
  }
}

/**
 * Adds the reason of a refused copy to a clipboard result: `data-lt-copy-refused` on the grid.
 * Read it after the grid renders again.
 */
export function withRefusal(grid: Element, result: ClipboardResult): ClipboardResult {
  const refused = grid.closest('.lt-grid')?.getAttribute('data-lt-copy-refused')
  return isRefusal(refused) ? { ...result, refused } : result
}

const REFUSALS: readonly string[] = ['notLoaded', 'failed', 'tooLarge', 'manyRanges']
const isRefusal = (value: string | null | undefined): value is CopyRefusalReason =>
  value !== null && value !== undefined && REFUSALS.includes(value)

/** The text of a part of the live region of a grid: `message` or `edit`. */
export function liveText(grid: Element, part: string): string {
  const root = grid.closest('.lt-grid-root')
  return root?.querySelector(`.lt-live [data-live="${part}"]`)?.textContent?.trim() ?? ''
}

/** A point in client coordinates: the target of a drag outside the cells. */
export interface DragPoint {
  x: number
  y: number
}

/**
 * A drag with the primary button, as a browser sends it: `pointerdown` and `mousedown` on the
 * start element, `pointermove` and `mousemove` at the point, a hold of `holdMs` ms with the
 * pointer still, then `pointerup` and `mouseup`. As in a browser, the mouse events do not come
 * when the `pointerdown` prevents its default. The moves and the release go to the element at
 * the point, or to the document when the point is outside the window.
 */
export async function dragPointer(start: Element, to: DragPoint, holdMs = 0): Promise<void> {
  const doc = start.ownerDocument
  const from = start.getBoundingClientRect()
  const base = { bubbles: true, cancelable: true, composed: true, button: 0, view: doc.defaultView }
  const pointer = { ...base, pointerId: 1, pointerType: 'mouse', isPrimary: true }
  const at = (x: number, y: number) => ({ clientX: x, clientY: y })
  const down = at(from.left + from.width / 2, from.top + from.height / 2)
  const target = () => doc.elementFromPoint(to.x, to.y) ?? doc
  const pressed = start.dispatchEvent(
    new PointerEvent('pointerdown', { ...pointer, ...down, buttons: 1 }),
  )
  if (pressed) start.dispatchEvent(new MouseEvent('mousedown', { ...base, ...down, buttons: 1 }))
  const send = (type: 'move' | 'up') => {
    const buttons = type === 'move' ? 1 : 0
    const point = at(to.x, to.y)
    target().dispatchEvent(new PointerEvent(`pointer${type}`, { ...pointer, ...point, buttons }))
    if (pressed)
      target().dispatchEvent(new MouseEvent(`mouse${type}`, { ...base, ...point, buttons }))
  }
  send('move')
  if (holdMs > 0) await new Promise(resolve => setTimeout(resolve, holdMs))
  send('up')
}

/** Drags the fill handle of a grid to the center of a box (a cell), and drops it there. */
export function dragFillHandle(grid: HTMLElement, to: BoundingBox): void {
  const handle = grid.querySelector<HTMLElement>('.lt-fill-handle')
  if (handle === null) throw new Error(`${PREFIX} the grid shows no fill handle.`)
  const from = handle.getBoundingClientRect()
  const init = { bubbles: true, cancelable: true, pointerId: 1, button: 0, isPrimary: true }
  const at = { clientX: to.x + to.width / 2, clientY: to.y + to.height / 2 }
  handle.dispatchEvent(
    new PointerEvent('pointerdown', { ...init, clientX: from.left, clientY: from.top }),
  )
  handle.dispatchEvent(new PointerEvent('pointermove', { ...init, ...at }))
  handle.dispatchEvent(new PointerEvent('pointerup', { ...init, ...at }))
}
