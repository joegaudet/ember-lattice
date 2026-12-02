// Helpers for the play functions of the UI stories. Menus and popovers render in a portal, so
// the menu helpers search the document, not the story element.
import { center, tick, until } from '../play.ts'

/** The ids of the body rows that the grid in `root` shows. */
export const rowIds = (root: HTMLElement): string[] =>
  Array.from(root.querySelectorAll('.lt-body .lt-row[data-row-id]')).map(
    el => el.getAttribute('data-row-id') ?? '',
  )

/** True when the two lists have the same items in the same order. */
export const same = (a: readonly string[], b: readonly string[]) =>
  a.length === b.length && a.every((v, i) => v === b[i])

/** The menu item with the text `label`, or undefined. */
export const menuItem = (label: string): HTMLElement | undefined =>
  Array.from(document.querySelectorAll<HTMLElement>('[role^="menuitem"]')).find(
    el => el.textContent?.trim() === label,
  )

/** True when no menu and no dialog is open. */
export const noPopup = () => document.querySelector('[role="menu"], [role="dialog"]') === null

/** Sends a `contextmenu` event at the center of an element, and waits. */
export async function contextMenuOn(el: Element): Promise<void> {
  const { x, y } = center(el)
  el.dispatchEvent(
    new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: x, clientY: y }),
  )
  await tick()
}

/** The trimmed texts of the elements of `selector` in `root`. */
export const texts = (root: ParentNode, selector: string): string[] =>
  Array.from(root.querySelectorAll(selector)).map(el => el.textContent?.trim() ?? '')

/** As `until`, but the error message comes from `describe` at the time of the failure. */
export async function untilShow(check: () => boolean, describe: () => string): Promise<void> {
  try {
    await until(check, 'check')
  } catch {
    throw new Error(`timed out: ${describe()}`)
  }
}
