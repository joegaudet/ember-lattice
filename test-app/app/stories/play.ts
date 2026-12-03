// Helpers for the play functions of the stories. Stories are app code, so they cannot use the
// harnesses of @ember-lattice/test-support; these helpers use the DOM and Jig's `settled`.
import { settled } from '@jig-ts/ember'

const frame = () => new Promise<number>(resolve => requestAnimationFrame(resolve))

/** The element of `selector` in the story, or an error. */
export function query<E extends Element = HTMLElement>(root: HTMLElement, selector: string): E {
  const el = root.querySelector<E>(selector)
  if (el === null) throw new Error(`no element for ${selector}`)
  return el
}

/** Waits until `check` is true, for at most `frames` animation frames. */
export async function until(check: () => boolean, label: string, frames = 60): Promise<void> {
  for (let i = 0; i < frames; i++) {
    await settled()
    if (check()) return
    await frame()
  }
  throw new Error(`timed out: ${label}`)
}

/** Presses a key on the element with the focus, and waits for Ember. */
export async function press(key: string): Promise<void> {
  const target = document.activeElement ?? document.body
  for (const type of ['keydown', 'keyup']) {
    target.dispatchEvent(new KeyboardEvent(type, { key, bubbles: true, cancelable: true }))
  }
  await settled()
  await frame()
}

/** Waits for Ember and one animation frame. */
export async function tick(): Promise<void> {
  await settled()
  await frame()
}

/** Clicks an element (a pointer down, a mouse down, the up events and a click), and waits. */
export async function click(el: Element, init: MouseEventInit = {}): Promise<void> {
  const options = { bubbles: true, cancelable: true, button: 0, ...init }
  el.dispatchEvent(new PointerEvent('pointerdown', { ...options, isPrimary: true }))
  el.dispatchEvent(new MouseEvent('mousedown', options))
  if (el instanceof HTMLElement) el.focus()
  el.dispatchEvent(new PointerEvent('pointerup', { ...options, isPrimary: true }))
  el.dispatchEvent(new MouseEvent('mouseup', options))
  el.dispatchEvent(new MouseEvent('click', options))
  await tick()
}

/** Sends a key down and a key up to an element, and waits. */
export async function keyOn(el: Element, key: string, init: KeyboardEventInit = {}) {
  for (const type of ['keydown', 'keyup']) {
    el.dispatchEvent(new KeyboardEvent(type, { key, bubbles: true, cancelable: true, ...init }))
  }
  await tick()
}

/** Puts a value in an input, a textarea or a select, sends `input` and `change`, and waits. */
export async function fillIn(el: Element, value: string): Promise<void> {
  if (!(
    el instanceof HTMLInputElement ||
    el instanceof HTMLTextAreaElement ||
    el instanceof HTMLSelectElement
  )) {
    throw new Error('fillIn needs an input, a textarea or a select')
  }
  el.focus()
  el.value = value
  el.dispatchEvent(new Event('input', { bubbles: true }))
  el.dispatchEvent(new Event('change', { bubbles: true }))
  await tick()
}

/** Moves the pointer over an element (pointer and mouse over and enter events), and waits. */
export async function hover(el: Element): Promise<void> {
  for (const type of ['pointerover', 'pointerenter']) {
    el.dispatchEvent(new PointerEvent(type, { bubbles: type === 'pointerover' }))
  }
  for (const type of ['mouseover', 'mouseenter']) {
    el.dispatchEvent(new MouseEvent(type, { bubbles: type === 'mouseover' }))
  }
  await tick()
}

/** The center of an element, in client coordinates. */
export function center(el: Element): { x: number; y: number } {
  const r = el.getBoundingClientRect()
  return { x: r.left + r.width / 2, y: r.top + r.height / 2 }
}

/**
 * Drags with the pointer from `from` to a point (in client coordinates), in `steps` moves. The
 * events go to `from`; the moves and the up go to the document as well, as a browser does
 * with pointer capture.
 */
export async function drag(
  from: Element,
  to: { x: number; y: number },
  { steps = 5 }: { steps?: number } = {},
): Promise<void> {
  const start = center(from)
  const base = { bubbles: true, cancelable: true, pointerId: 1, isPrimary: true, button: 0 }
  from.dispatchEvent(
    new PointerEvent('pointerdown', { ...base, clientX: start.x, clientY: start.y, buttons: 1 }),
  )
  await tick()
  for (let i = 1; i <= steps; i++) {
    const x = start.x + ((to.x - start.x) * i) / steps
    const y = start.y + ((to.y - start.y) * i) / steps
    const move = new PointerEvent('pointermove', { ...base, clientX: x, clientY: y, buttons: 1 })
    ;(document.elementFromPoint(x, y) ?? from).dispatchEvent(move)
    await tick()
  }
  const up = new PointerEvent('pointerup', { ...base, clientX: to.x, clientY: to.y })
  ;(document.elementFromPoint(to.x, to.y) ?? from).dispatchEvent(up)
  await tick()
}
