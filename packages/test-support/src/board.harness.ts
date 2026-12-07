import { ComponentHarness, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Selector } from '@harnessed-ts/core'
import { ListHarness } from './list.harness.ts'

const PREFIX = '@ember-lattice/test-support:'

const frame = () => new Promise(resolve => requestAnimationFrame(resolve))

interface Point {
  clientX: number
  clientY: number
}

/**
 * The Lattice board (`role=region`). Use `BoardHarness.named(env, label)` to find a board by
 * its accessible name. It reads only the DOM and the ARIA in the M3 contract, section 2. The
 * card reads see the rendered cards only: each lane is a virtual list. The moves send DOM events,
 * so they need an in-page driver (`@harnessed-ts/ember`, `@harnessed-ts/dom`).
 */
@Harness({ host: role('region') })
export class BoardHarness extends ComponentHarness {
  /** The board with this accessible name (`aria-label`). */
  static named<T extends BoardHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    label: string,
    parentScope: readonly Selector[] = [],
  ): T {
    const board = new this(env, parentScope)
    board._scope = [...parentScope, role('region', { name: label })]
    return board
  }

  /** The lane keys (`data-lane`), in order. */
  async lanes(): Promise<string[]> {
    return this.#lanes().map(lane => lane.dataset['lane'] ?? '')
  }

  /** The `ListHarness` of the listbox in a lane. */
  async lane(key: string): Promise<ListHarness> {
    const label = this.#lane(key).querySelector('.lt-list')?.getAttribute('aria-label') ?? ''
    return ListHarness.named(this._env, label, 'listbox', this._scope)
  }

  /** The IDs of the rendered cards in a lane, in order. */
  async cardsIn(key: string): Promise<string[]> {
    return this.#options(this.#lane(key)).map(card => card.dataset['itemId'] ?? '')
  }

  /** The text of the lane heading (`role=heading`): the lane label and its card count. */
  async laneTitle(key: string): Promise<string> {
    const title = this.#lane(key).querySelector('[role="heading"]')
    return title?.textContent?.replace(/\s+/g, ' ').trim() ?? ''
  }

  /** The text of the live region (`.lt-board-live`). */
  async announcement(): Promise<string> {
    return this.#board().querySelector('.lt-board-live')?.textContent?.trim() ?? ''
  }

  /** The `aria-live` value of the live region, and whether it is visually hidden (1px or less). */
  async liveRegion(): Promise<{ live: string | null; hidden: boolean }> {
    const live = this.#board().querySelector('.lt-board-live')
    if (live === null) throw new Error(`${PREFIX} the board has no live region.`)
    return {
      live: live.getAttribute('aria-live'),
      hidden: live.getBoundingClientRect().width <= 1,
    }
  }

  /**
   * The inner markup of the board, without comments, without the space between tags and
   * without the generated `emberN` IDs: to compare two boards.
   */
  async markup(): Promise<string> {
    return this.#board()
      .innerHTML.replace(/<!--.*?-->/g, '')
      .replace(/>\s+</g, '><')
      .replace(/ember\d+/g, 'ember')
  }

  /** True when the board is the first element in its parent: no element renders before it. */
  async isFirstInParent(): Promise<boolean> {
    return this.#board().previousElementSibling === null
  }

  /** The role of the lane title, and whether it is the label of the lane (`aria-labelledby`). */
  async laneHeading(key: string): Promise<{ role: string | null; labelsLane: boolean }> {
    const lane = this.#lane(key)
    const title = lane.querySelector('.lt-board-lane-title')
    if (title === null) throw new Error(`${PREFIX} the lane "${key}" has no title.`)
    return {
      role: title.getAttribute('role'),
      labelsLane: title.id !== '' && lane.getAttribute('aria-labelledby') === title.id,
    }
  }

  /** The text of the pointer drag preview (`.lt-board-drag-preview`), or `null`. */
  async dragPreview(): Promise<string | null> {
    const preview = document.querySelector('.lt-board-drag-preview')
    return preview === null ? null : (preview.textContent ?? '').replace(/\s+/g, ' ').trim()
  }

  /** Starts a pointer drag of a card: `pointerdown` at its center, then a move of 10 px down. */
  async startDrag(cardId: string): Promise<void> {
    const card = this.#card(cardId)
    this.#dragAt = center(card)
    await this.#pointer(card, 'pointerdown', this.#dragAt)
    await this.#pointer(document.documentElement, 'pointermove', {
      ...this.#dragAt,
      clientY: this.#dragAt.clientY + 10,
    })
  }

  /** Ends the drag of `startDrag`: `pointerup` at the start point. */
  async endDrag(): Promise<void> {
    if (this.#dragAt === undefined) throw new Error(`${PREFIX} no drag started.`)
    await this.#pointer(document.documentElement, 'pointerup', this.#dragAt)
    this.#dragAt = undefined
  }

  #dragAt: Point | undefined

  /** True while a pointer drag shows its preview (`.lt-board-drag-preview`). */
  async isDragging(): Promise<boolean> {
    return document.querySelector('.lt-board-drag-preview') !== null
  }

  /**
   * Drags a card with the pointer to `toIndex` in `toLane` (the index after the move), and drops
   * it. shortcut: the drop place must be rendered; scroll the lane first for a place far down.
   */
  async drag(cardId: string, toLane: string, toIndex: number): Promise<void> {
    const card = this.#card(cardId)
    const start = center(card)
    const target = this.#dropPoint(card, cardId, toLane, toIndex)
    await this.#pointer(card, 'pointerdown', start)
    await this.#pointer(card, 'pointermove', { ...start, clientY: start.clientY + 5 })
    await this.#pointer(card, 'pointermove', target)
    await this.#pointer(card, 'pointerup', target)
  }

  /**
   * Focuses a card and presses the keys on the element with the focus, one at a time. The keys
   * are sent as given: for example `[' ', 'ArrowRight', ' ']` picks up, moves and drops.
   */
  async keyboardMove(cardId: string, keys: readonly string[]): Promise<void> {
    this.#card(cardId).focus()
    await this.press(...keys)
  }

  /** Presses the keys on the element with the focus, one at a time, as `keyboardMove` does. */
  async press(...keys: string[]): Promise<void> {
    for (const key of keys) {
      const target = document.activeElement ?? this.#board()
      for (const type of ['keydown', 'keyup']) {
        target.dispatchEvent(
          new KeyboardEvent(type, { key, bubbles: true, cancelable: true, composed: true }),
        )
      }
      // The board renders, then moves the focus to the card in a microtask.
      await this.self.waitFor('visible')
      await frame()
    }
  }

  /** The ID of the card with the focus, or null when no card of the board has it. */
  async focusedCard(): Promise<string | null> {
    const active = document.activeElement
    if (!(active instanceof HTMLElement) || !this.#board().contains(active)) return null
    return active.closest<HTMLElement>('.lt-list-item')?.dataset['itemId'] ?? null
  }

  /** The ID of the card that a keyboard move holds (`data-picked-up`), or null. */
  async pickedUpCard(): Promise<string | null> {
    const card = this.#board().querySelector<HTMLElement>('.lt-list-item[data-picked-up]')
    return card?.dataset['itemId'] ?? null
  }

  /** The 0-based place of a rendered card in its lane (`data-index`). */
  async cardIndex(cardId: string): Promise<number> {
    return Number(this.#card(cardId).dataset['index'])
  }

  /** A point that drops at `toIndex`: in the upper half of the card that is there now. */
  #dropPoint(card: HTMLElement, cardId: string, toLane: string, toIndex: number): Point {
    const lane = this.#lane(toLane)
    const sameLane = card.closest('.lt-board-lane') === lane
    const from = Number(card.dataset['index'])
    // The data-index of the card that the dropped card goes before.
    const before = sameLane && from <= toIndex ? toIndex + 1 : toIndex
    const options = this.#options(lane).filter(el => el.dataset['itemId'] !== cardId)
    const next = options.find(el => Number(el.dataset['index']) === before)
    if (next) {
      const box = next.getBoundingClientRect()
      return { clientX: box.left + box.width / 2, clientY: box.top + Math.min(2, box.height / 4) }
    }
    const prev = options.find(el => Number(el.dataset['index']) === before - 1)
    if (prev) {
      const box = prev.getBoundingClientRect()
      return { clientX: box.left + box.width / 2, clientY: box.bottom - 1 }
    }
    const scroller = lane.querySelector<HTMLElement>('.lt-list-scroller')
    if (options.length === 0 && toIndex === 0 && scroller) return center(scroller)
    throw new Error(`${PREFIX} the place ${toIndex} in the lane "${toLane}" is not rendered.`)
  }

  async #pointer(target: Element, type: string, at: Point) {
    target.dispatchEvent(
      new PointerEvent(type, {
        pointerId: 1,
        button: 0,
        bubbles: true,
        cancelable: true,
        composed: true,
        ...at,
      }),
    )
    await this.self.waitFor('visible')
  }

  /**
   * The board element, for the actions that the harnessed `Query` API does not have. This works
   * only with an in-page driver.
   */
  #board(): HTMLElement {
    if (globalThis.document === undefined) {
      throw new Error(`${PREFIX} this action needs an in-page driver (ember or dom).`)
    }
    const host = this._scope.findLast(selector => selector.type === 'role')
    const name = host?.type === 'role' ? host.options?.name : undefined
    // shortcut: finds the board in the whole document, not in the parent scope.
    const boards = [...document.querySelectorAll<HTMLElement>('.lt-board[role="region"]')].filter(
      board => {
        const label = board.getAttribute('aria-label') ?? ''
        if (name === undefined) return true
        return name instanceof RegExp ? name.test(label) : label === name
      },
    )
    if (boards.length !== 1) throw new Error(`${PREFIX} expected 1 board named "${String(name)}".`)
    return boards[0]!
  }

  #lanes(): HTMLElement[] {
    return [...this.#board().querySelectorAll<HTMLElement>(':scope > .lt-board-lane')]
  }

  #lane(key: string): HTMLElement {
    const lane = this.#lanes().find(el => el.dataset['lane'] === key)
    if (lane === undefined) throw new Error(`${PREFIX} the board has no lane "${key}".`)
    return lane
  }

  #options(lane: HTMLElement): HTMLElement[] {
    return [...lane.querySelectorAll<HTMLElement>('.lt-list-item')].sort(
      (a, b) => Number(a.dataset['index']) - Number(b.dataset['index']),
    )
  }

  #card(id: string): HTMLElement {
    const card = this.#board().querySelector<HTMLElement>(
      `.lt-board-lane .lt-list-item[data-item-id="${CSS.escape(id)}"]`,
    )
    if (card === null) throw new Error(`${PREFIX} the card "${id}" is not rendered.`)
    return card
  }
}

function center(el: Element): Point {
  const box = el.getBoundingClientRect()
  return { clientX: box.left + box.width / 2, clientY: box.top + box.height / 2 }
}
