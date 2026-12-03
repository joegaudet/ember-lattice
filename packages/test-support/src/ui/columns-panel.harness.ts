import { ByRole, ComponentHarness, createQuery, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Query, Selector } from '@harnessed-ts/core'
import type { Modifiers } from '../grid.harness.ts'
import { dragTo, elementWithRole, focused, PREFIX, sendKey, visibleText } from './dom.ts'

/** The zones of the columns panel, by their accessible names. */
export type ZoneName = 'Row groups' | 'Values' | 'Column labels'

/** Waits until the element of `scope` shows, so the app has settled after an in-page event. */
function settle(env: EnvConfig, scope: readonly Selector[]): Promise<void> {
  return createQuery(env, scope.slice(0, -1), scope[scope.length - 1]!).waitFor('visible')
}

/** The tree element of a columns panel scope. */
function treeOf(scope: readonly Selector[]): HTMLElement {
  return elementWithRole(
    scope.slice(0, scope.findLastIndex(s => s.type === 'role' && s.role === 'tree') + 1),
  )
}

/**
 * One column in the columns tree (`role=treeitem`). Get it from `ColumnsPanelHarness.item()`.
 * The drags and the keys with modifiers send DOM events (in-page only).
 */
@Harness({ host: role('treeitem') })
export class ColumnItemHarness extends ComponentHarness {
  #label = ''

  static named(env: EnvConfig, label: string, treeScope: readonly Selector[]): ColumnItemHarness {
    const item = new ColumnItemHarness(env, treeScope)
    item._scope = [...treeScope, role('treeitem', { name: label })]
    item.#label = label
    return item
  }

  /** `aria-checked`: `true` when the columns show, `false` when hidden, `mixed` in part. */
  async checked(): Promise<'true' | 'false' | 'mixed'> {
    return ((await this.self.attribute('aria-checked')) ?? 'false') as 'true' | 'false' | 'mixed'
  }

  /** `aria-level`: 1 for a root column. */
  async level(): Promise<number> {
    return Number(await this.self.attribute('aria-level'))
  }

  /** `aria-expanded` of a group, or `null` for a leaf column. */
  async expanded(): Promise<boolean | null> {
    const value = await this.self.attribute('aria-expanded')
    return value === null ? null : value === 'true'
  }

  /** The `data-column-id`. */
  async columnId(): Promise<string> {
    return (await this.self.attribute('data-column-id')) ?? ''
  }

  async isTabStop(): Promise<boolean> {
    return (await this.self.attribute('tabindex')) === '0'
  }

  /** True when the item has the focus (in-page only). */
  async isFocused(): Promise<boolean> {
    const active = focused()
    return active?.getAttribute('role') === 'treeitem' && visibleText(active) === this.#label
  }

  /** Clicks the label: it shows or hides the columns of the item. */
  async toggle(): Promise<void> {
    await createQuery(this._env, this._scope, { type: 'text', text: this.#label }).click()
  }

  async focus(): Promise<void> {
    await this.self.focus()
  }

  /**
   * Presses a key on the item, for example `ArrowDown` or `' '`. With modifiers (Alt+G, Alt+V,
   * Alt+P, Alt+ArrowUp) it sends the key events in the page.
   */
  async press(key: string, modifiers?: Modifiers): Promise<void> {
    if (modifiers === undefined) return this.self.press(key)
    await this.self.focus()
    const target = focused()
    if (target === null) throw new Error(`${PREFIX} the item "${this.#label}" took no focus.`)
    sendKey(target, key, modifiers)
    await settle(this._env, this._parentScope)
  }

  /** Drags the item and drops it on another item: the columns go before it. */
  async dragTo(other: ColumnItemHarness): Promise<void> {
    dragTo(this.#element(), other.#element())
    await settle(this._env, this._parentScope)
  }

  /** Drags the item to a zone of the panel. */
  async dragToZone(zone: ZoneName): Promise<void> {
    const panel = treeOf(this._scope).parentElement
    const target = [...(panel?.querySelectorAll('[role="group"]') ?? [])].find(
      el => el.getAttribute('aria-label') === zone,
    )
    if (target === undefined) throw new Error(`${PREFIX} the panel has no zone "${zone}".`)
    dragTo(this.#element(), target)
    await settle(this._env, this._parentScope)
  }

  #element(): HTMLElement {
    const found = [...treeOf(this._scope).querySelectorAll<HTMLElement>('[role="treeitem"]')].find(
      el => visibleText(el) === this.#label,
    )
    if (found === undefined) throw new Error(`${PREFIX} the tree has no item "${this.#label}".`)
    return found
  }
}

/** A column in a zone (`role=group`, named by the column). Get it from `DropZoneHarness.chip()`. */
@Harness({ host: role('group') })
export class ZoneChipHarness extends ComponentHarness {
  @ByRole('button') private accessor removeButton!: Query

  static named(env: EnvConfig, name: string, zoneScope: readonly Selector[]): ZoneChipHarness {
    const chip = new ZoneChipHarness(env, zoneScope)
    chip._scope = [...zoneScope, role('group', { name })]
    return chip
  }

  #select(prefix: string): Query {
    return createQuery(
      this._env,
      this._scope,
      role('combobox', { name: new RegExp(`^${prefix} `) }),
    )
  }

  /** The aggregate of a value ("sum", "avg", ...). */
  async aggregate(): Promise<string> {
    return this.#select('Aggregate of').inputValue()
  }

  async setAggregate(fn: string): Promise<void> {
    await this.#select('Aggregate of').selectOption(fn)
  }

  /** The "Show as" mode of a value: `''` (no calculation), `percentOfGrandTotal`, ... */
  async showAs(): Promise<string> {
    return this.#select('Show').inputValue()
  }

  /** The labels of the "Show as" modes, in order. */
  async showAsLabels(): Promise<string[]> {
    const options = createQuery(
      this._env,
      [...this._scope, role('combobox', { name: /^Show / })],
      role('option'),
    )
    return options.map(option => option.text())
  }

  async setShowAs(mode: string): Promise<void> {
    await this.#select('Show').selectOption(mode)
  }

  /** Clicks ✕: it removes the column from the zone. */
  async remove(): Promise<void> {
    await this.removeButton.click()
  }

  async isTabStop(): Promise<boolean> {
    return (await this.self.attribute('tabindex')) === '0'
  }

  async keyShortcuts(): Promise<string | null> {
    return this.self.attribute('aria-keyshortcuts')
  }

  /** True when the chip has the focus (in-page only). */
  async isFocused(): Promise<boolean> {
    const active = focused()
    const host = this._scope[this._scope.length - 1]!
    const name = host.type === 'role' ? host.options?.name : undefined
    return active?.getAttribute('role') === 'group' && active.getAttribute('aria-label') === name
  }

  /** Alt+ArrowUp or Alt+ArrowDown on the chip: it moves in its zone (in-page only). */
  async move(direction: 'up' | 'down'): Promise<void> {
    await this.self.focus()
    const target = focused()
    if (target === null) throw new Error(`${PREFIX} the chip took no focus.`)
    sendKey(target, direction === 'up' ? 'ArrowUp' : 'ArrowDown', { altKey: true })
    await settle(this._env, this._parentScope)
  }
}

/** A zone of the columns panel (`role=group`): "Row groups", "Values" or "Column labels". */
@Harness({ host: role('group') })
export class DropZoneHarness extends ComponentHarness {
  static named(env: EnvConfig, zone: ZoneName, panelScope: readonly Selector[]): DropZoneHarness {
    const harness = new DropZoneHarness(env, panelScope)
    harness._scope = [...panelScope, role('group', { name: zone })]
    return harness
  }

  /** The column names in the zone, in order. */
  async columns(): Promise<string[]> {
    const chips = createQuery(this._env, this._scope, role('group'))
    return chips.map(async chip => (await chip.attribute('aria-label')) ?? '')
  }

  /** The chip of a column in the zone. */
  chip(column: string): ZoneChipHarness {
    return ZoneChipHarness.named(this._env, column, this._scope)
  }
}

/**
 * The columns panel: the columns tree (`role=tree`, "Columns"), the "Pivot mode" checkbox and
 * the zones. The panel root has no role, so the zones and the checkbox are found in the parent
 * scope (the side bar panel, or the root).
 */
@Harness({ host: role('tree', { name: 'Columns' }) })
export class ColumnsPanelHarness extends ComponentHarness {
  @ByRole('treeitem') private accessor items!: Query

  /** The `data-column-id` of each item, in order. */
  async itemIds(): Promise<string[]> {
    return this.items.map(async item => (await item.attribute('data-column-id')) ?? '')
  }

  /** The item with this label. */
  item(label: string): ColumnItemHarness {
    return ColumnItemHarness.named(this._env, label, this._scope)
  }

  /** The number of items that are a tab stop. The APG tree has one. */
  async tabStops(): Promise<number> {
    const stops = await this.items.filter(async item => (await item.attribute('tabindex')) === '0')
    return stops.length
  }

  /** The accessible name of the tree. */
  async label(): Promise<string | null> {
    return this.self.attribute('aria-label')
  }

  /** A zone. "Values" and "Column labels" show only with pivot state. */
  zone(name: ZoneName): DropZoneHarness {
    return DropZoneHarness.named(this._env, name, this._parentScope)
  }

  /** True when the panel shows this zone. */
  async hasZone(name: ZoneName): Promise<boolean> {
    return (await this.zone(name).count()) > 0
  }

  #pivotBox(): Query {
    return createQuery(this._env, this._parentScope, role('checkbox', { name: 'Pivot mode' }))
  }

  /** True when "Pivot mode" is checked. */
  async pivotMode(): Promise<boolean> {
    return this.#pivotBox().isChecked()
  }

  /** Clicks "Pivot mode". */
  async togglePivotMode(): Promise<void> {
    await this.#pivotBox().click()
  }
}
