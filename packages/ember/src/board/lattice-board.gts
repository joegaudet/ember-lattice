// LatticeBoard: the Board surface (docs/prd/2026-12-01-m3-list-board-contract/index.html, section 2). Each lane is a
// LatticeList listbox. A move is an edit: the board calls @onMove and does not change @items.
// While the move promise is in progress, the card shows its new place (an override).
//
// Two forms give the lanes. The engine form gives `@lanes` and `@laneLabel`, and the block is the
// content of a card. The template form (ADR 0028, FR-10) has no `@lanes`: the block declares the
// lanes with `<b.Lane>` and the card content with `<b.Card>` (`./declarations.gts`).
//
// `@swimlanes` adds a second dimension (ADR 0034): one row for each swimlane, and in each row one
// cell for each lane. A cell is a lane list. With no `@swimlanes`, the DOM has no row element.
import Component from '@glimmer/component'
import { cached, tracked } from '@glimmer/tracking'
import { assert } from '@ember/debug'
import { on } from '@ember/modifier'
import { registerDestructor } from '@ember/destroyable'
import type Owner from '@ember/owner'
import { getOwner } from '@ember/owner'
import { guidFor } from '@ember/object/internals'
import { htmlSafe } from '@ember/template'
import type { SafeString } from '@ember/template'
import type { TOC } from '@ember/component/template-only'
import { modifier } from 'ember-modifier'
import { waitForPromise } from '@ember/test-waiters'
import is from '@sindresorhus/is'
import { latticeLocale } from '@ember-lattice/core'
import type { LatticeLocale, LatticeLocaleTextOverride } from '@ember-lattice/core'
import { isRTL } from '@ember-joinery/primitives/direction'
import { visuallyHidden } from '@ember-joinery/primitives/visually-hidden'
import LatticeList from '../list/lattice-list.gts'
import { CardMode, DeclareMode, HeaderMode, laneRegistry } from './declarations.gts'
import type { BoardDeclarations, BoardLaneHeaderBlock, DeclaredLane } from './declarations.gts'

/**
 * What the default block gets: in the engine form (with `@lanes`), an item; in the template form
 * (no `@lanes`), the declarations.
 */
export type LatticeBoardBlock<T, K, L> = [L] extends [undefined] ? BoardDeclarations<T, K> : T

/**
 * `L` is the type of `@lanes`: `undefined` in the template form. Glint infers it from the args,
 * so the block gets the type of its form.
 */
export interface LatticeBoardSignature<
  T,
  K,
  L extends ReadonlyArray<unknown> | undefined = ReadonlyArray<K>,
  S = unknown,
> {
  Element: HTMLDivElement
  Args: {
    /** All the items of the board. */
    items: ReadonlyArray<T>
    /** The accessible name of the board. */
    label: string
    /** The ID of an item. Default: the `id` key of the item, as text. */
    getItemId?: (item: T) => string
    /**
     * The engine form: the lane keys, in order. With `@lanes`, the block is the content of each
     * card. With no `@lanes`, the block declares the lanes (`<b.Lane>`) and the card (`<b.Card>`).
     */
    lanes?: L & ReadonlyArray<K>
    /** The lane key of an item. */
    laneOf: (item: T) => K
    /** The engine form: the label of a lane. Default: the lane key as text. */
    laneLabel?: (lane: K) => string
    /**
     * The swimlane keys, in order: a second dimension of lanes. Each swimlane is a row, with one
     * cell for each lane. Give `@swimlaneOf` too.
     */
    swimlanes?: ReadonlyArray<S>
    /** The swimlane key of an item. Required with `@swimlanes`. */
    swimlaneOf?: (item: T) => S
    /** The label of a swimlane. Default: the swimlane key as text. */
    swimlaneLabel?: (swimlane: S) => string
    /**
     * Called when the user drops a card. `toIndex` is the index in `toLane` after the move.
     * With `@swimlanes`, `toSwimlane` and `fromSwimlane` give the swimlanes; else they are
     * undefined. Return a promise: the card shows the new place until it settles, and goes back
     * on reject.
     */
    onMove?: (
      item: T,
      toLane: K,
      toIndex: number,
      fromLane: K,
      toSwimlane: S | undefined,
      fromSwimlane: S | undefined,
    ) => unknown
    /** The estimated card height in px, before the lane measures a card. */
    estimateSize?: number
    /** The name of a card in the announcements. The default is the text of the card. */
    cardLabel?: (item: T) => string
    /** The heading level of the lane titles, one more than the heading above the board. Default 3. */
    headingLevel?: number
    /** Locale text that replaces the owner text and the English defaults for this board (ADR 0024). */
    localeText?: LatticeLocaleTextOverride
  }
  Blocks: {
    /**
     * The engine form (`@lanes`): the content of a card, for each item. The template form (no
     * `@lanes`): the declarations, `<b.Lane>` for each lane and `<b.Card>` for the card content.
     */
    default: [LatticeBoardBlock<T, K, L>]
  }
}

/** A cell: a lane in a swimlane. With no `@swimlanes`, the swimlane is undefined. */
interface Cell<K> {
  lane: K
  swimlane: unknown
}

interface Place<K> extends Cell<K> {
  index: number
}

/** A card that the keyboard has picked up. */
interface Held<T, K> {
  id: string
  item: T
  name: string
  from: Place<K>
}

/** A pointer drag after the threshold. Positions are in board px (CSS px of the board). */
interface Drag<T, K> extends Held<T, K> {
  to: Place<K> | null
  line: number
  x: number
  y: number
  width: number
}

interface LaneView<T, K> {
  key: K
  dataLane: string
  /** The swimlane key as text, or undefined with no `@swimlanes`. */
  dataSwimlane: string | undefined
  label: string
  /** The name of the lane listbox: the lane label, with the swimlane label in a swimlane. */
  listLabel: string
  titleId: string
  items: ReadonlyArray<T>
  /** The template form: the context of the `<:header>` block of the lane, or null. */
  header: BoardLaneHeaderBlock<K> | null
}

/** A swimlane row: its title and count. */
interface SwimlaneView {
  dataSwimlane: string
  label: string
  titleId: string
  count: number
}

interface RowView<T, K> {
  /** The key of the row in the `#each`: the swimlane key as text. */
  key: string
  /** Null with no `@swimlanes`: the lanes then render with no row element. */
  swimlane: SwimlaneView | null
  lanes: Array<LaneView<T, K>>
}

/** A swimlane row (role=group, with a heading), or only the block with no swimlane. */
const SwimlaneRow: TOC<{
  Args: { swimlane: SwimlaneView | null; headingLevel: number }
  Blocks: { default: [] }
}> = <template>
  {{~#if @swimlane~}}
    <div
      class='lt-board-swimlane'
      role='group'
      aria-labelledby={{@swimlane.titleId}}
      data-swimlane={{@swimlane.dataSwimlane}}
    >
      <div
        class='lt-board-swimlane-title'
        id={{@swimlane.titleId}}
        role='heading'
        aria-level={{@headingLevel}}
      >
        {{@swimlane.label}}
        <span class='lt-board-lane-count'>{{@swimlane.count}}</span>
      </div>
      {{yield}}
    </div>
  {{~else~}}
    {{yield}}
  {{~/if~}}
</template>

/** A press must move this far, in px, before it becomes a drag. */
const DRAG_THRESHOLD = 4
/** The pointer scrolls a lane when it is this near (client px) to the top or the bottom edge. */
const SCROLL_EDGE = 32
/** The most px that a lane scrolls in one frame. */
const SCROLL_STEP = 12

const STEPS: Partial<Record<string, number>> = { ArrowUp: -1, ArrowDown: 1 }
const SIDES: Partial<Record<string, number>> = { ArrowLeft: -1, ArrowRight: 1 }

const px = (n: number) => `${Math.round(n * 100) / 100}px`
const sameLane = (a: unknown, b: unknown) => Object.is(a, b)

/** The default item ID: the `id` key of the item, as text. */
function defaultItemId(item: unknown): string {
  const id: unknown = is.object(item) ? (item as Record<string, unknown>)['id'] : undefined
  assert(
    'LatticeBoard: give @getItemId, or items with an `id` key',
    is.string(id) || is.number(id) || is.bigint(id),
  )
  return String(id)
}

/** The keys that are in the list more than one time. */
function duplicateKeys(keys: ReadonlyArray<unknown>): unknown[] {
  return keys.filter((key, i) => keys.findIndex(other => sameLane(other, key)) !== i)
}

/** The rendered options of a lane, in index order. */
const optionsIn = (lane: Element, skip: string) =>
  [...lane.querySelectorAll<HTMLElement>('.lt-list-item')]
    .filter(el => el.dataset['itemId'] !== skip)
    .sort((a, b) => Number(a.dataset['index']) - Number(b.dataset['index']))

export default class LatticeBoard<
  T,
  K,
  L extends ReadonlyArray<unknown> | undefined = undefined,
  S = unknown,
> extends Component<LatticeBoardSignature<T, K, L, S>> {
  /** The cards out of their data place: picked up, or with a move in progress. */
  @tracked private overrides: ReadonlyMap<string, { place: Place<K>; token: object }> = new Map()
  @tracked private held: Held<T, K> | null = null
  @tracked private drag: Drag<T, K> | null = null
  @tracked message = ''

  private _root: HTMLElement | null = null
  /** A card to focus when it renders, and while it is picked up. */
  private _focusId: string | null = null
  private _suppressClick = false
  private _endDrag: (() => void) | null = null

  /** The template form: the `<b.Lane>` declarations of the block. */
  registry = laneRegistry()

  constructor(owner: Owner, args: LatticeBoardSignature<T, K, L, S>['Args']) {
    super(owner, args)
    registerDestructor(this, () => this._endDrag?.())
  }

  private get boardId() {
    return guidFor(this)
  }

  /** True in the template form: the block declares the lanes and the card. */
  get declared(): boolean {
    return this.args.lanes === undefined
  }

  /** The block value of its form: the type of the block depends on `@lanes` (`L`). */
  asBlock = (value: unknown) => value as LatticeBoardBlock<T, K, L>

  // The template form reads the registry. Nothing reads it before the declarations block, which
  // renders before `div.lt-board`: a registration writes tracked state (ADR 0028).

  /** The lane keys, in order: `@lanes`, or the `<b.Lane>` declarations in template order. */
  @cached get laneKeys(): ReadonlyArray<K> {
    const lanes = this.args.lanes
    if (lanes !== undefined) return lanes
    const keys = this.registry.items.map(lane => lane.key as K)
    const twice = duplicateKeys(keys)
    assert(
      `LatticeBoard "${this.args.label}": two lanes have the key "${twice.map(String).join('", "')}"`,
      twice.length === 0,
    )
    return keys
  }

  /** The template form: the declared lanes by key. */
  @cached private get declaredLanes(): Map<unknown, DeclaredLane> {
    return new Map(this.registry.items.map(lane => [lane.key, lane]))
  }

  /** The label of a lane: `@laneLabel`, or the `@label` of its declaration. */
  private labelOf(lane: K): string {
    if (!this.declared) return this.args.laneLabel?.(lane) ?? String(lane)
    return this.declaredLanes.get(lane)?.label ?? String(lane)
  }

  @cached private get itemById(): Map<string, T> {
    return new Map(this.args.items.map(item => [this.idOf(item), item]))
  }

  /** True when the board has `@swimlanes`. */
  get swimlaned(): boolean {
    return this.args.swimlanes !== undefined
  }

  /** The swimlane keys, in order. With no `@swimlanes`, one swimlane with the key undefined. */
  @cached get swimlaneKeys(): ReadonlyArray<unknown> {
    const keys = this.args.swimlanes
    if (keys === undefined) return [undefined]
    assert(
      `LatticeBoard "${this.args.label}": give @swimlaneOf with @swimlanes`,
      this.args.swimlaneOf !== undefined,
    )
    const twice = duplicateKeys(keys)
    assert(
      `LatticeBoard "${this.args.label}": two swimlanes have the key "${twice.map(String).join('", "')}"`,
      twice.length === 0,
    )
    return keys
  }

  private swimlaneOf(item: T): unknown {
    return this.swimlaned ? this.args.swimlaneOf?.(item) : undefined
  }

  private swimlaneLabelOf(swimlane: unknown): string {
    return this.args.swimlaneLabel?.(swimlane as S) ?? String(swimlane)
  }

  /** The name of a cell: the lane label, and the swimlane label on a board with swimlanes. */
  private cellLabel(cell: Cell<K>): string {
    const lane = this.labelOf(cell.lane)
    if (!this.swimlaned) return lane
    return this.l.t('board.cell', { lane, swimlane: this.swimlaneLabelOf(cell.swimlane) })
  }

  /** The items of each cell (swimlane, then lane), from the data only. */
  @cached private get baseCells(): Map<unknown, Map<K, T[]>> {
    const rows = new Map(
      this.swimlaneKeys.map(swimlane => [
        swimlane,
        new Map<K, T[]>(this.laneKeys.map(key => [key, []])),
      ]),
    )
    for (const item of this.args.items)
      rows.get(this.swimlaneOf(item))?.get(this.args.laneOf(item))?.push(item)
    return rows
  }

  /** The items of each cell, with the overrides. A cell with no override keeps its array. */
  @cached get cellItems(): Map<unknown, Map<K, ReadonlyArray<T>>> {
    const rows = new Map(
      [...this.baseCells].map(([swimlane, lanes]) => [
        swimlane,
        new Map<K, ReadonlyArray<T>>(lanes),
      ]),
    )
    for (const [id, { place }] of this.overrides) {
      const item = this.itemById.get(id)
      const row = rows.get(place.swimlane)
      if (item === undefined || row === undefined || !row.has(place.lane)) continue
      for (const lanes of rows.values()) {
        for (const [key, items] of lanes) {
          if (items.includes(item))
            lanes.set(
              key,
              items.filter(i => i !== item),
            )
        }
      }
      const target = [...(row.get(place.lane) ?? [])]
      target.splice(Math.min(place.index, target.length), 0, item)
      row.set(place.lane, target)
    }
    return rows
  }

  private itemsIn(cell: Cell<K>): ReadonlyArray<T> {
    return this.cellItems.get(cell.swimlane)?.get(cell.lane) ?? []
  }

  @cached get rows(): Array<RowView<T, K>> {
    const laneCount = this.laneKeys.length
    return this.swimlaneKeys.map((swimlane, s) => {
      const lanes = this.laneKeys.map((key, i) => {
        const cell = { lane: key, swimlane }
        const label = this.labelOf(key)
        const items = this.itemsIn(cell)
        const header = this.declared && this.declaredLanes.get(key)?.hasHeader === true
        return {
          key,
          dataLane: String(key),
          dataSwimlane: this.swimlaned ? String(swimlane) : undefined,
          label,
          listLabel: this.cellLabel(cell),
          titleId: `${this.boardId}-lane-${s * laneCount + i}`,
          items,
          header: header ? { key, label, count: items.length } : null,
        }
      })
      const view: SwimlaneView | null = this.swimlaned
        ? {
            dataSwimlane: String(swimlane),
            label: this.swimlaneLabelOf(swimlane),
            titleId: `${this.boardId}-swimlane-${s}`,
            count: lanes.reduce((sum, lane) => sum + lane.items.length, 0),
          }
        : null
      return { key: String(swimlane), swimlane: view, lanes }
    })
  }

  idOf = (item: T): string => this.args.getItemId?.(item) ?? defaultItemId(item)

  get headingLevel() {
    return this.args.headingLevel ?? 3
  }

  /** The heading level of the lane titles: one more, under a swimlane title. */
  get laneHeadingLevel() {
    return this.headingLevel + (this.swimlaned ? 1 : 0)
  }

  get heldId() {
    return this.held?.id
  }

  /** The style of the drop line in a lane, or undefined. It reads only the drag. */
  lineFor = (lane: K, swimlane: string | undefined): SafeString | undefined => {
    const drag = this.drag
    if (drag === null || drag.to === null || !sameLane(drag.to.lane, lane)) return undefined
    if (this.swimlaned && String(drag.to.swimlane) !== swimlane) return undefined
    return htmlSafe(`inset-block-start: ${px(drag.line)}`)
  }

  get previewStyle(): SafeString {
    const drag = this.drag
    if (drag === null) return htmlSafe('')
    return htmlSafe(
      `position: absolute; left: 0; top: 0; pointer-events: none; inline-size: ${px(drag.width)}; ` +
        `transform: translate(${px(drag.x)}, ${px(drag.y)})`,
    )
  }

  // Places and announcements ------------------------------------------------------------------

  /** The locale text of this component (ADR 0024): `@localeText`, then the owner text. */
  @cached get l(): LatticeLocale {
    return latticeLocale(getOwner(this), this.args.localeText)
  }

  private placeOf(id: string): Place<K> | null {
    const item = this.itemById.get(id)
    if (item === undefined) return null
    for (const [swimlane, lanes] of this.cellItems) {
      for (const [lane, items] of lanes) {
        const index = items.indexOf(item)
        if (index >= 0) return { lane, swimlane, index }
      }
    }
    return null
  }

  private countIn(cell: Cell<K>) {
    return this.itemsIn(cell).length
  }

  /** The params of a place in a message: the cell label, the position and the card count. */
  private where(place: Place<K>) {
    const lane = this.cellLabel(place)
    return { lane, position: place.index + 1, total: this.countIn(place) }
  }

  private setOverride(id: string, place: Place<K> | null): object {
    const next = new Map(this.overrides)
    const token = {}
    if (place === null) next.delete(id)
    else next.set(id, { place, token })
    this.overrides = next
    return token
  }

  /** Drop a card: call @onMove, and show the new place while its promise is in progress. */
  private commit(card: Held<T, K>, to: Place<K>) {
    const token = this.setOverride(card.id, to)
    this.message = this.l.t('board.dropped', { card: card.name, ...this.where(to) })
    if (
      sameLane(to.lane, card.from.lane) &&
      sameLane(to.swimlane, card.from.swimlane) &&
      to.index === card.from.index
    ) {
      this.setOverride(card.id, null)
      return
    }
    const settle = (failed: boolean) => {
      if (this.isDestroying || this.overrides.get(card.id)?.token !== token) return
      this.setOverride(card.id, null)
      if (failed) {
        this.message = this.l.t('board.moveFailed', {
          card: card.name,
          lane: this.cellLabel(card.from),
        })
      }
    }
    let result: unknown
    try {
      result = this.args.onMove?.(
        card.item,
        to.lane,
        to.index,
        card.from.lane,
        to.swimlane as S | undefined,
        card.from.swimlane as S | undefined,
      )
    } catch (error) {
      // A throw is a failure, as a reject is. The app still gets its error.
      settle(true)
      throw error
    }
    // Not a test waiter: a test must see the card in its new place while the promise waits.
    if (is.promise(result))
      result.then(
        () => settle(false),
        () => settle(true),
      )
    else settle(false)
  }

  // Modifiers ---------------------------------------------------------------------------------

  setup = modifier((root: HTMLElement) => {
    this._root = root
    const doc = root.ownerDocument
    doc.addEventListener('pointerdown', this.onDocumentPointerDown, { capture: true })
    return () => {
      doc.removeEventListener('pointerdown', this.onDocumentPointerDown, { capture: true })
      this._root = null
    }
  })

  /** On each card: mark the picked-up card, and give it the focus when it renders or moves. */
  // The held ID and the index are arguments so that the modifier runs again when they change.
  card = modifier((el: HTMLElement, [id, heldId]: [string, string | undefined, number]) => {
    const option = el.closest<HTMLElement>('.lt-list-item')
    if (option === null) return
    option.toggleAttribute('data-picked-up', id === heldId)
    // When the picked-up card leaves the DOM, it can come back in another lane, or not at all.
    const teardown = id === heldId ? () => this.checkHeld() : undefined
    if (id !== this._focusId) return teardown
    if (heldId !== id) this._focusId = null
    // After the render: a focus fires `focusin`, and the lane list writes tracked state there.
    queueMicrotask(() => {
      if (!option.isConnected) return
      option.focus({ preventScroll: true })
      option.scrollIntoView({ block: 'nearest', inline: 'nearest' })
    })
    return teardown
  })

  // Keyboard ----------------------------------------------------------------------------------

  /** The option of a board card that is the event target, or null. */
  private cardOf(target: EventTarget | null): HTMLElement | null {
    if (!(target instanceof HTMLElement) || !target.classList.contains('lt-list-item')) return null
    const lane = target.closest('.lt-board-lane')
    return lane !== null && lane.closest('.lt-board') === this._root ? target : null
  }

  /** The lane elements of this board (not of a board in a card), in cell order. */
  private laneElements(): HTMLElement[] {
    const root = this._root
    if (root === null) return []
    return [...root.querySelectorAll<HTMLElement>('.lt-board-lane')].filter(
      el => el.closest('.lt-board') === root,
    )
  }

  /** The DOM order is the cell order: the swimlanes, then the lanes in each one. */
  private laneElement(cell: Cell<K>): HTMLElement | null {
    const lane = this.laneKeys.indexOf(cell.lane)
    const swimlane = this.swimlaneKeys.indexOf(cell.swimlane)
    if (lane < 0 || swimlane < 0) return null
    return this.laneElements()[swimlane * this.laneKeys.length + lane] ?? null
  }

  // In the capture phase: the lane listbox must not see Space (select) or the arrows of a move.
  onKeyDown = (event: KeyboardEvent) => {
    const option = this.cardOf(event.target)
    const id = option?.dataset['itemId']
    if (option === null || id === undefined || this.drag !== null) return
    const held = this.held
    if (held === null) {
      if (event.key !== ' ') return
      this.stop(event)
      this.pickUp(id, option)
      return
    }
    if (held.id !== id) return
    const step = STEPS[event.key]
    const side = SIDES[event.key]
    if (event.key === ' ' || event.key === 'Enter') {
      this.stop(event)
      this.held = null
      this.commit(held, this.placeOf(id) ?? held.from)
    } else if (event.key === 'Escape') {
      this.stop(event)
      this.cancel(held)
    } else if (step !== undefined) {
      this.stop(event)
      this.moveInLane(held, step)
    } else if (side !== undefined) {
      this.stop(event)
      this.moveToLane(held, option, isRTL(option) ? -side : side)
    }
  }

  /** Put a picked-up card back in its old place. */
  private cancel(held: Held<T, K>) {
    this.held = null
    this.setOverride(held.id, null)
    this.message = this.itemById.has(held.id)
      ? this.l.t('board.moveCanceled', { card: held.name, ...this.where(held.from) })
      : this.l.t('board.moveCanceledRemoved', { card: held.name })
  }

  /** Cancel a keyboard move when the user goes out of the board: the card keeps no focus. */
  private leave(target: EventTarget | null) {
    const held = this.held
    const root = this._root
    if (held === null || root === null || !(target instanceof Node) || root.contains(target)) return
    this._focusId = null
    this.cancel(held)
  }

  // The focus goes to an element out of the board (Tab). A focusout with no `relatedTarget`
  // also comes when the lane moves the card in the DOM, so it does not cancel.
  onFocusOut = (event: FocusEvent) => this.leave(event.relatedTarget)

  // A press out of the board, also on content that cannot have the focus.
  onDocumentPointerDown = (event: PointerEvent) => this.leave(event.target)

  /** After the render: cancel the keyboard move if the picked-up card is not rendered. */
  private checkHeld() {
    const check = new Promise<void>(resolve =>
      setTimeout(() => {
        resolve()
        const held = this.held
        const root = this._root
        if (held === null || this.isDestroying || root === null) return
        if (root.querySelector(`.lt-list-item[data-item-id="${CSS.escape(held.id)}"]`)) return
        this._focusId = null
        this.cancel(held)
      }),
    )
    void waitForPromise(check)
  }

  private stop(event: Event) {
    event.preventDefault()
    event.stopPropagation()
  }

  private pickUp(id: string, option: HTMLElement) {
    const item = this.itemById.get(id)
    const from = this.placeOf(id)
    if (item === undefined || from === null) return
    const name = this.nameOf(item, option)
    this.held = { id, item, name, from }
    this._focusId = id
    this.message = this.l.t('board.pickedUp', { card: name })
  }

  /** Move up or down in the cell. Past the end of the cell, go to the next or previous swimlane. */
  private moveInLane(held: Held<T, K>, step: number) {
    const place = this.placeOf(held.id)
    if (place === null) return
    const index = place.index + step
    if (index >= 0 && index < this.countIn(place)) {
      this.moveTo(held, { ...place, index })
      return
    }
    const next = this.swimlaneKeys.indexOf(place.swimlane) + step
    if (!this.swimlaned || next < 0 || next >= this.swimlaneKeys.length) return
    const cell = { lane: place.lane, swimlane: this.swimlaneKeys[next] }
    this.moveTo(held, { ...cell, index: step < 0 ? this.countIn(cell) : 0 })
  }

  /** Move to the next or the previous lane, at the height of the card in the view. */
  private moveToLane(held: Held<T, K>, option: HTMLElement, side: number) {
    const place = this.placeOf(held.id)
    const lane =
      place === null ? undefined : this.laneKeys[this.laneKeys.indexOf(place.lane) + side]
    const laneEl =
      place === null || lane === undefined
        ? null
        : this.laneElement({ lane, swimlane: place.swimlane })
    if (place === null || lane === undefined || laneEl === null) return
    const top = option.getBoundingClientRect().top
    const options = optionsIn(laneEl, held.id)
    const next = options.find(el => {
      const box = el.getBoundingClientRect()
      return box.top + box.height / 2 > top
    })
    const last = options.at(-1)
    const index =
      next !== undefined
        ? Number(next.dataset['index'])
        : last !== undefined
          ? Number(last.dataset['index']) + 1
          : 0
    this.moveTo(held, { lane, swimlane: place.swimlane, index })
  }

  private moveTo(held: Held<T, K>, place: Place<K>) {
    this.setOverride(held.id, place)
    this.message = this.l.t('board.moved', { card: held.name, ...this.where(place) })
  }

  // Pointer -----------------------------------------------------------------------------------

  onPointerDown = (event: PointerEvent) => {
    this._suppressClick = false
    if (event.button !== 0 || this.held !== null || this._endDrag !== null) return
    const option =
      event.target instanceof Element ? this.cardOf(event.target.closest('.lt-list-item')) : null
    const id = option?.dataset['itemId']
    const root = this._root
    if (option === null || id === undefined || root === null) return
    const doc = root.ownerDocument
    const startX = event.clientX
    const startY = event.clientY
    let card: Held<T, K> | null = null
    let grab = { x: 0, y: 0, width: 0 }
    let last = { x: startX, y: startY }
    let frame = 0

    const scrollLoop = () => {
      frame = 0
      if (this.drag === null) return
      const lane = this.drag.to === null ? null : this.laneElement(this.drag.to)
      const scroller = lane?.querySelector<HTMLElement>('.lt-list-scroller')
      const box = scroller?.getBoundingClientRect()
      if (!scroller || box === undefined) return
      const speed =
        last.y < box.top + SCROLL_EDGE
          ? -SCROLL_STEP * (1 - (last.y - box.top) / SCROLL_EDGE)
          : last.y > box.bottom - SCROLL_EDGE
            ? SCROLL_STEP * (1 - (box.bottom - last.y) / SCROLL_EDGE)
            : 0
      if (speed === 0) return
      scroller.scrollTop += speed
      this.track(card, grab, last.x, last.y)
      frame = requestAnimationFrame(scrollLoop)
    }

    const move = (e: PointerEvent) => {
      if (e.pointerId !== event.pointerId) return
      last = { x: e.clientX, y: e.clientY }
      if (card === null) {
        if (Math.hypot(e.clientX - startX, e.clientY - startY) < DRAG_THRESHOLD) return
        card = this.startDrag(id, option)
        if (card === null) return end(e)
        const box = option.getBoundingClientRect()
        const ratio = this.ratio()
        grab = {
          x: (startX - box.left) / ratio,
          y: (startY - box.top) / ratio,
          width: box.width / ratio,
        }
        try {
          option.setPointerCapture(event.pointerId)
        } catch {
          // An event that a test makes has no pointer to capture.
        }
      }
      this.track(card, grab, e.clientX, e.clientY)
      if (frame === 0) frame = requestAnimationFrame(scrollLoop)
    }

    const end = (e: PointerEvent | null) => {
      if (e !== null && e.pointerId !== event.pointerId) return
      const drag = this.drag
      cleanup()
      if (card === null) return
      // The click after a drag must not select the card. The next press clears this.
      this._suppressClick = true
      if (e?.type === 'pointerup' && drag !== null && drag.to !== null) this.commit(card, drag.to)
    }

    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'Escape' || card === null) return
      this.stop(e)
      this.message = this.l.t('board.moveCanceled', { card: card.name, ...this.where(card.from) })
      card = null
      cleanup()
    }

    const onUp = (e: PointerEvent) => end(e)

    const cleanup = () => {
      doc.removeEventListener('pointermove', move)
      doc.removeEventListener('pointerup', onUp)
      doc.removeEventListener('pointercancel', onUp)
      doc.removeEventListener('keydown', onKey, { capture: true })
      if (frame !== 0) cancelAnimationFrame(frame)
      frame = 0
      try {
        if (option.hasPointerCapture(event.pointerId)) option.releasePointerCapture(event.pointerId)
      } catch {
        // As above.
      }
      this._endDrag = null
      if (!this.isDestroying && this.drag !== null) this.drag = null
    }

    doc.addEventListener('pointermove', move)
    doc.addEventListener('pointerup', onUp)
    doc.addEventListener('pointercancel', onUp)
    doc.addEventListener('keydown', onKey, { capture: true })
    this._endDrag = cleanup
  }

  private startDrag(id: string, option: HTMLElement): Held<T, K> | null {
    const item = this.itemById.get(id)
    const from = this.placeOf(id)
    if (item === undefined || from === null) return null
    return { id, item, name: this.nameOf(item, option), from }
  }

  private nameOf(item: T, option: HTMLElement) {
    return this.args.cardLabel?.(item) ?? option.textContent?.trim() ?? ''
  }

  /** Client px to board px: a transform on the page (the test container scale) changes it. */
  private ratio() {
    const root = this._root
    if (root === null || root.offsetWidth === 0) return 1
    return root.getBoundingClientRect().width / root.offsetWidth || 1
  }

  /** Update the preview and the drop place for a pointer at (x, y), in client px. */
  private track(
    card: Held<T, K> | null,
    grab: { x: number; y: number; width: number },
    x: number,
    y: number,
  ) {
    const root = this._root
    if (card === null || root === null) return
    const ratio = this.ratio()
    const board = root.getBoundingClientRect()
    let to: Place<K> | null = null
    let line = 0
    const laneEls = this.laneElements()
    const cells = this.swimlaneKeys.flatMap(swimlane =>
      this.laneKeys.map(lane => ({ lane, swimlane })),
    )
    for (const [i, { lane, swimlane }] of cells.entries()) {
      const laneEl = laneEls[i]
      const box = laneEl?.getBoundingClientRect()
      if (laneEl === undefined || box === undefined || x < box.left || x >= box.right) continue
      // With swimlanes, the pointer must also be in the row (its title, or its cells).
      const row = this.swimlaned ? laneEl.closest('.lt-board-swimlane') : null
      const rowBox = row?.getBoundingClientRect()
      if (rowBox !== undefined && (y < rowBox.top || y >= rowBox.bottom)) continue
      const scroller = laneEl.querySelector<HTMLElement>('.lt-list-scroller')
      const view = scroller?.getBoundingClientRect() ?? box
      const options = optionsIn(laneEl, card.id)
      const next = options.find(el => {
        const r = el.getBoundingClientRect()
        return r.top + r.height / 2 > y
      })
      const prev = options.at(-1)
      let index = 0
      let at = view.top
      if (next !== undefined) {
        index = Number(next.dataset['index'])
        at = next.getBoundingClientRect().top
      } else if (prev !== undefined) {
        index = Number(prev.dataset['index']) + 1
        at = prev.getBoundingClientRect().bottom
      }
      // The index after the card leaves its own lane.
      if (
        sameLane(lane, card.from.lane) &&
        sameLane(swimlane, card.from.swimlane) &&
        card.from.index < index
      )
        index -= 1
      to = { lane, swimlane, index }
      line = (Math.max(view.top, Math.min(at, view.bottom)) - box.top) / ratio
    }
    this.drag = {
      ...card,
      to,
      line,
      x: (x - board.left) / ratio - grab.x,
      y: (y - board.top) / ratio - grab.y,
      width: grab.width,
    }
  }

  // In the capture phase: the click after a drag must not reach the lane listbox.
  onClick = (event: MouseEvent) => {
    if (!this._suppressClick) return
    this._suppressClick = false
    this.stop(event)
  }

  <template>
    {{~! The template form (ADR 0028): the declarations render first, and render no element. ~}}
    {{~#if this.declared~}}
      <DeclareMode @registry={{this.registry}} as |b|>{{yield (this.asBlock b)}}</DeclareMode>
    {{~/if~}}
    <div
      class='lt-board'
      role='region'
      aria-label={{@label}}
      data-swimlanes={{if this.swimlaned ''}}
      {{this.setup}}
      {{on 'keydown' this.onKeyDown capture=true}}
      {{on 'click' this.onClick capture=true}}
      {{on 'pointerdown' this.onPointerDown}}
      {{on 'focusout' this.onFocusOut}}
      ...attributes
    >
      {{#each this.rows key='key' as |row|}}
        <SwimlaneRow @swimlane={{row.swimlane}} @headingLevel={{this.headingLevel}}>
          {{#each row.lanes key='dataLane' as |lane|}}
            <div
              class='lt-board-lane'
              role='group'
              aria-labelledby={{lane.titleId}}
              data-lane={{lane.dataLane}}
              data-swimlane={{lane.dataSwimlane}}
            >
              {{! Glimmer has no dynamic tag, so the title is a heading by role at any level. }}
              <div
                class='lt-board-lane-title'
                id={{lane.titleId}}
                role='heading'
                aria-level={{this.laneHeadingLevel}}
              >
                {{#if lane.header}}
                  <HeaderMode @target={{lane.key}} @ctx={{lane.header}} as |b|>{{yield
                      (this.asBlock b)
                    }}</HeaderMode>
                {{else}}
                  {{lane.label}}
                  <span class='lt-board-lane-count'>{{lane.items.length}}</span>
                {{/if}}
              </div>
              <LatticeList
                @items={{lane.items}}
                @label={{lane.listLabel}}
                @role='listbox'
                @getItemId={{this.idOf}}
                @estimateSize={{@estimateSize}}
                @localeText={{@localeText}}
                as |item index|
              >
                {{! A touch pan on a card starts a drag: the browser does not scroll. }}
                <div
                  class='lt-board-card'
                  style='touch-action: none'
                  {{this.card (this.idOf item) this.heldId index}}
                >
                  {{#if this.declared}}
                    <CardMode @item={{item}} as |b|>{{yield (this.asBlock b)}}</CardMode>
                  {{else}}
                    {{yield (this.asBlock item)}}
                  {{/if}}
                </div>
              </LatticeList>
              {{#let (this.lineFor lane.key lane.dataSwimlane) as |line|}}
                {{#if line}}
                  <div class='lt-board-drop-line' style={{line}}></div>
                {{/if}}
              {{/let}}
            </div>
          {{/each}}
        </SwimlaneRow>
      {{/each}}
      <div class='lt-board-live' aria-live='assertive' {{visuallyHidden}}>{{this.message}}</div>
      {{#if this.drag}}
        <div class='lt-board-drag-preview' aria-hidden='true' style={{this.previewStyle}}>
          {{#if this.declared}}
            <CardMode @item={{this.drag.item}} as |b|>{{yield (this.asBlock b)}}</CardMode>
          {{else}}
            {{yield (this.asBlock this.drag.item)}}
          {{/if}}
        </div>
      {{/if}}
    </div>
  </template>
}
