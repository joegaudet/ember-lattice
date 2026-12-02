// The in-page parts of the UI harnesses: the actions and reads that the harnessed `Query` API
// does not have (a key with modifiers, a drag, the focused element, the order of mixed roles).
// They work only with an in-page driver (`@harnessed-ts/ember`, `@harnessed-ts/dom`).
import type { ScopedHarness, Selector } from '@harnessed-ts/core'
import type { Modifiers } from '../grid.harness.ts'

export const PREFIX = '@ember-lattice/test-support:'

/** A parent of a UI harness: another harness (for example a `GridHarness`) or a scope. */
export type Parent = ScopedHarness | readonly Selector[]

export function scopeOf(parent: Parent): readonly Selector[] {
  return Array.isArray(parent) ? parent : (parent as ScopedHarness)._scope
}

export function page(): Document {
  if (globalThis.document === undefined) {
    throw new Error(`${PREFIX} this action needs an in-page driver (ember or dom).`)
  }
  return document
}

/** True when the accessible label (`aria-label`) of an element matches. */
function labelMatches(element: Element, name: string | RegExp | undefined): boolean {
  if (name === undefined) return true
  const label = element.getAttribute('aria-label') ?? ''
  return name instanceof RegExp ? name.test(label) : label === name
}

/**
 * The one element in the page with this explicit role and `aria-label`. The last role selector
 * of `scope` gives the role and the name when no role is given.
 * shortcut: finds in the whole document, not in the parent scope; scope it if pages show two.
 */
export function elementWithRole(
  scope: readonly Selector[],
  kind?: string,
  name?: string | RegExp,
): HTMLElement {
  const host = scope.findLast(selector => selector.type === 'role')
  const role = kind ?? (host?.type === 'role' ? host.role : '')
  const label = kind === undefined && host?.type === 'role' ? host.options?.name : name
  const found = [...page().querySelectorAll<HTMLElement>(`[role="${role}"]`)].filter(el =>
    labelMatches(el, label),
  )
  if (found.length !== 1) {
    throw new Error(`${PREFIX} expected 1 ${role} named "${String(label)}", found ${found.length}.`)
  }
  return found[0]!
}

/** The text of an element without its `aria-hidden` parts, with the spaces collapsed. */
export function visibleText(element: Element): string {
  const parts: string[] = []
  for (const node of element.childNodes) {
    if (node instanceof Element && node.getAttribute('aria-hidden') === 'true') continue
    parts.push(node instanceof Element ? visibleText(node) : (node.textContent ?? ''))
  }
  return parts.join(' ').replace(/\s+/g, ' ').trim()
}

/** The element with the focus, or `null` when it is the body. */
export function focused(): HTMLElement | null {
  const active = page().activeElement
  return active instanceof HTMLElement && active !== page().body ? active : null
}

/** Sends `keydown` and `keyup`. A letter gets the `code` of its key (`KeyG`), as a browser sends. */
export function sendKey(target: Element, key: string, modifiers: Modifiers = {}): void {
  const code = /^[a-z]$/i.test(key) ? `Key${key.toUpperCase()}` : key
  for (const type of ['keydown', 'keyup']) {
    target.dispatchEvent(
      new KeyboardEvent(type, {
        key,
        code,
        bubbles: true,
        cancelable: true,
        composed: true,
        ...modifiers,
      }),
    )
  }
}

/** Drags `source` and drops it on `target`: `dragstart`, `dragover`, `drop` with one transfer. */
export function dragTo(source: Element, target: Element): void {
  const dataTransfer = new DataTransfer()
  const send = (el: Element, type: string) =>
    el.dispatchEvent(new DragEvent(type, { bubbles: true, cancelable: true, dataTransfer }))
  send(source, 'dragstart')
  send(target, 'dragover')
  send(target, 'drop')
  send(source, 'dragend')
}
