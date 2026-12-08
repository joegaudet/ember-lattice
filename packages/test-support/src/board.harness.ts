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
 *
 * On a board with `@swimlanes`, each lane read and action takes an optional swimlane key. With
 * no swimlane key, it uses the lane in the first swimlane.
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

  /** The lane keys (`data-lane`), in order. With swimlanes, each key one time. */
  async lanes(): Promise<string[]> {
    return [...new Set(this.#lanes().map(lane => lane.dataset['lane'] ?? ''))]
  }

  /** The swimlane keys (`data-swimlane`), in order. Empty on a board with no swimlanes. */
  async swimlanes(): Promise<string[]> {
    return this.#swimlanes().map(row => row.dataset['swimlane'] ?? '')
  }

  /** The `ListHarness` of the listbox in a lane (in a swimlane). */
  async lane(key: string, swimlane?: string): Promise<ListHarness> {
    const list = this.#lane(key, swimlane).querySelector('.lt-list')
    return ListHarness.named(
      this._env,
      list?.getAttribute('aria-label') ?? '',
      'listbox',
      this._scope,
    )
  }

  /** The IDs of the rendered cards in a lane (in a swimlane), in order. */
  async cardsIn(key: string, swimlane?: string): Promise<string[]> {
    return this.#options(this.#lane(key, swimlane)).map(card => card.dataset['itemId'] ?? '')
  }

  /** The text of the lane heading (`role=heading`): the lane label and its card count. */
  async laneTitle(key: string, swimlane?: string): Promise<string> {
    return text(this.#lane(key, swimlane).querySelector('[role="heading"]'))
  }

  /** The text of the swimlane heading: the swimlane label and its card count. */
  async swimlaneTitle(key: string): Promise<string> {
    const row = this.#swimlanes().find(el => el.dataset['swimlane'] === key)
    if (row === undefined) throw new Error(`${PREFIX} the board has no swimlane "${key}".`)
    return text(row.querySelector(':scope > [role="heading"]'))
  }

  /** The text of the live region (`.lt-board-live`). */
  async announcement(): Promise<string> {
    return this.#board().querySelector('.lt-board-live')?.textContent?.trim() ?? ''
  }

  /**
   * Drags a card with the pointer to `toIndex` in `toLane` (the index after the move), and drops
   * it. On a board with swimlanes, `toSwimlane` gives the swimlane of the drop.
   * shortcut: the drop place must be rendered; scroll the lane first for a place far down.
   */
  async drag(cardId: string, toLane: string, toIndex: number, toSwimlane?: string): Promise<void> {
    const card = this.#card(cardId)
    const start = center(card)
    const target = this.#dropPoint(card, cardId, this.#lane(toLane, toSwimlane), toIndex)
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

  /** A point that drops at `toIndex`: in the upper half of the card that is there now. */
  #dropPoint(card: HTMLElement, cardId: string, lane: HTMLElement, toIndex: number): Point {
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
    const name = lane.dataset['lane'] ?? ''
    throw new Error(`${PREFIX} the place ${toIndex} in the lane "${name}" is not rendered.`)
  }

  async #pointer(target: HTMLElement, type: string, at: Point) {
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

  /** The lanes of this board, not of a board in a card. With swimlanes, the lanes of each row. */
  #lanes(): HTMLElement[] {
    const board = this.#board()
    return [...board.querySelectorAll<HTMLElement>('.lt-board-lane')].filter(
      lane => lane.closest('.lt-board') === board,
    )
  }

  #swimlanes(): HTMLElement[] {
    return [...this.#board().querySelectorAll<HTMLElement>(':scope > .lt-board-swimlane')]
  }

  #lane(key: string, swimlane?: string): HTMLElement {
    const lane = this.#lanes().find(
      el =>
        el.dataset['lane'] === key &&
        (swimlane === undefined || el.dataset['swimlane'] === swimlane),
    )
    if (lane !== undefined) return lane
    const where = swimlane === undefined ? '' : ` in the swimlane "${swimlane}"`
    throw new Error(`${PREFIX} the board has no lane "${key}"${where}.`)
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

function text(el: Element | null): string {
  return el?.textContent?.replace(/\s+/g, ' ').trim() ?? ''
}

function center(el: Element): Point {
  const box = el.getBoundingClientRect()
  return { clientX: box.left + box.width / 2, clientY: box.top + box.height / 2 }
}
