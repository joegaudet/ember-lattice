// Selectors and checks for the play functions of the row stories.

/** The body row with the 1-based `aria-rowindex`, in the grid with `label`. */
export const row = (ariaRow: number, label?: string) =>
  `${label === undefined ? '' : `.lt-grid[aria-label="${label}"] `}.lt-row[aria-rowindex="${ariaRow}"]`

/** The cell with the 1-based `aria-colindex` in a row. */
export const cell = (ariaRow: number, col: number, label?: string) =>
  `${row(ariaRow, label)} > [aria-colindex="${col}"]`

/** The text of an element, or an empty string. */
export const text = (root: HTMLElement, selector: string) =>
  root.querySelector(selector)?.textContent?.trim() ?? ''

/** Throws when `ok` is false. */
export function expect(ok: boolean, message: string): void {
  if (!ok) throw new Error(message)
}

/** Scrolls an element and waits for the scroll event to reach the listeners. */
export async function scrollTo(el: HTMLElement, top: number): Promise<void> {
  el.scrollTop = top
  el.dispatchEvent(new Event('scroll'))
  await new Promise(resolve => requestAnimationFrame(resolve))
}
