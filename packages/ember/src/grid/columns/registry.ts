// The declarations of one grid (ADR 0028). Glimmer has no context, so the grid yields its
// declarations (`<g.Column>`, `<g.ColumnGroup>`) curried with a registry, and each declaration
// adds itself in its constructor. The grid renders its declarations block before
// `div.lt-grid-root`, and reads the registry after the block, so the first render has the
// headers (ADR 0026).
//
// Glimmer's development build forbids a change of tracked state that the same render has
// already read. A registration sets `revision`, so nothing may read `items` earlier in a render
// than the block that registers: not in the first render, and not in a later one, where a
// declaration that the block adds inside an `{{#if}}` registers while the render revalidates
// the template in order. A registration never reads what it writes: the list is a plain array.
import { tracked } from '@glimmer/tracking'

/** A declaration in a registry: a comment node in the DOM gives its template order. */
export interface Registered {
  readonly marker: Node
}

/**
 * Template order. In the first render, the constructor order is the template order. A
 * declaration that an `{{#if}}` adds later registers last, so the order comes from the markers:
 * the comment node that each declaration renders where it stands in the template.
 */
const byMarker = (a: Registered, b: Registered) => {
  const position = a.marker.compareDocumentPosition(b.marker)
  if (position & Node.DOCUMENT_POSITION_DISCONNECTED) return 0
  if (position & Node.DOCUMENT_POSITION_FOLLOWING) return -1
  if (position & Node.DOCUMENT_POSITION_PRECEDING) return 1
  return 0
}

export class ColumnRegistry<T extends Registered> {
  #items: T[] = []
  #counter = 0
  #ordered: readonly T[] = []
  #orderedAt = -1
  @tracked private revision = 0

  /** The declarations, in template order. */
  get items(): readonly T[] {
    const revision = this.revision
    if (revision !== this.#orderedAt) {
      this.#ordered = [...this.#items].sort(byMarker)
      this.#orderedAt = revision
    }
    return this.#ordered
  }

  add(item: T): void {
    this.#items = [...this.#items, item]
    this.revision = ++this.#counter
  }

  remove(item: T): void {
    if (!this.#items.includes(item)) return
    this.#items = this.#items.filter(other => other !== item)
    this.revision = ++this.#counter
  }
}
