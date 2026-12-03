// The columns tool panel: the APG tree pattern over the column groups. Each item is checked when
// its columns are visible. Drag an item, or press Alt+ArrowUp and Alt+ArrowDown, to reorder.
// Drop a column on a zone, or press Alt+G, Alt+V or Alt+P on it, to add it to the row groups, the
// values or the pivot columns. Press Alt+ArrowUp and Alt+ArrowDown on a zone chip to move it in
// its zone. The zone state has the shape of the wire request (`PivotState`).
import { fn as partial } from '@ember/helper'
import Component from '@glimmer/component'
import { cached, tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { renderSettled } from '@ember/renderer'
import { Minus, X } from 'lucide'
import { asBadge } from '@ember-joinery/ember/components/badge'
import Button from '@ember-joinery/ember/components/button'
import Checkbox from '@ember-joinery/ember/components/checkbox'
import Icon from '@ember-joinery/ember/components/icon'
import NativeSelect from '@ember-joinery/ember/components/native-select'
import type { CheckedState } from '@ember-joinery/primitives'
import { AGGREGATE_FNS } from '@ember-lattice/protocol'
import type { ColumnVO } from '@ember-lattice/protocol'
import type { LatticeLocaleKey } from '@ember-lattice/core'
import { applyPivotState, columnVO, pivotStateOf } from './pivot-state.ts'
import type { PivotState, ValueColumnVO } from './pivot-state.ts'
import { localeOf } from './locale.ts'
import type { LocaleArgs } from './locale.ts'
import { headerText } from './types.ts'
import type { UiColumn, UiShowValuesAs, UiTable } from './types.ts'

interface TreeNode {
  column: UiColumn
  level: number
  parent: TreeNode | undefined
  children: TreeNode[]
  /** The leaf IDs under the node, in the column order. */
  leaves: string[]
}

export interface ColumnsPanelSignature {
  Element: HTMLDivElement
  Args: LocaleArgs & {
    table: UiTable
    /**
     * The zone state, for a server row model. With it, the panel does not write the table: it
     * calls `onPivotChange`. Without it, the panel reads and writes the table `grouping` and
     * `columnPivoting` state.
     */
    pivot?: PivotState
    onPivotChange?: (state: PivotState) => void
  }
}

type ZoneKey = 'rowGroupCols' | 'valueCols' | 'pivotCols'

const ZONES = [
  {
    key: 'rowGroupCols',
    zone: 'group',
    label: 'ui.columnsPanel.rowGroups',
    hint: 'ui.columnsPanel.rowGroupsHint',
  },
  {
    key: 'valueCols',
    zone: 'values',
    label: 'ui.columnsPanel.values',
    hint: 'ui.columnsPanel.valuesHint',
  },
  {
    key: 'pivotCols',
    zone: 'pivot',
    label: 'ui.columnsPanel.columnLabels',
    hint: 'ui.columnsPanel.columnLabelsHint',
  },
] as const satisfies ReadonlyArray<{
  key: ZoneKey
  zone: string
  label: LatticeLocaleKey
  hint: LatticeLocaleKey
}>

/** Alt and a letter adds the item to a zone. The code is checked: macOS changes the Alt key. */
const ZONE_KEYS: Record<string, ZoneKey> = {
  g: 'rowGroupCols',
  v: 'valueCols',
  p: 'pivotCols',
}
const zoneKey = (event: KeyboardEvent): ZoneKey | undefined =>
  event.altKey
    ? (ZONE_KEYS[event.code.replace(/^Key/, '').toLowerCase()] ??
      ZONE_KEYS[event.key.toLowerCase()])
    : undefined

const DRAG_TYPE = 'application/x-lattice-column'

/** The "show values as" modes of a value. The empty value is no calculation. */
const SHOW_AS = [
  ['', 'ui.columnsPanel.noCalculation'],
  ['percentOfGrandTotal', 'ui.columnsPanel.percentOfGrandTotal'],
  ['percentOfRowTotal', 'ui.columnsPanel.percentOfRowTotal'],
  ['percentOfColumnTotal', 'ui.columnsPanel.percentOfColumnTotal'],
] as const satisfies ReadonlyArray<readonly [UiShowValuesAs | '', LatticeLocaleKey]>

/** The state of the Joinery checkbox that shows the `aria-checked` of an item. */
const checkState = (checked: string): CheckedState =>
  checked === 'mixed' ? 'indeterminate' : checked === 'true'

export class ColumnsPanel extends Component<ColumnsPanelSignature> {
  @tracked collapsed = new Set<string>()
  @tracked activeId: string | undefined
  private dragId: string | undefined

  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

  get leafOrder(): string[] {
    return this.args.table.getAllLeafColumns().map(c => c.id)
  }

  /** The tree, with the siblings in the column order. */
  @cached get roots(): TreeNode[] {
    const order = this.leafOrder
    const build = (column: UiColumn, level: number, parent?: TreeNode): TreeNode => {
      const node: TreeNode = { column, level, parent, children: [], leaves: [] }
      node.children = column.columns.map(c => build(c, level + 1, node))
      node.children.sort((a, b) => order.indexOf(a.leaves[0]!) - order.indexOf(b.leaves[0]!))
      node.leaves = node.children.length ? node.children.flatMap(c => c.leaves) : [column.id]
      return node
    }
    const roots = this.args.table.getAllColumns().map(c => build(c, 1))
    return roots.sort((a, b) => order.indexOf(a.leaves[0]!) - order.indexOf(b.leaves[0]!))
  }

  /** The items that show: the children of collapsed groups are left out. */
  @cached get items(): TreeNode[] {
    const out: TreeNode[] = []
    const walk = (nodes: TreeNode[]) => {
      for (const n of nodes) {
        out.push(n)
        if (!this.collapsed.has(n.column.id)) walk(n.children)
      }
    }
    walk(this.roots)
    return out
  }

  get rows() {
    const active = this.activeId ?? this.items[0]?.column.id
    return this.items.map(node => ({
      node,
      id: node.column.id,
      label: headerText(node.column),
      checked: this.checked(node),
      expanded: node.children.length ? String(!this.collapsed.has(node.column.id)) : undefined,
      tabindex: node.column.id === active ? '0' : '-1',
    }))
  }

  get state(): PivotState {
    return this.args.pivot ?? pivotStateOf(this.args.table)
  }

  /** The Values and Pivot zones need a place for their state: `@pivot` or the engine. */
  get hasPivot() {
    return this.args.pivot !== undefined || this.args.table.setColumnPivoting !== undefined
  }

  get keyShortcuts() {
    return this.hasPivot ? 'Alt+G Alt+V Alt+P' : 'Alt+G'
  }

  get zones() {
    const state = this.state
    const l = this.l
    return ZONES.filter(z => z.key === 'rowGroupCols' || this.hasPivot).map(z => ({
      ...z,
      label: l.t(z.label),
      hint: l.t(z.hint),
      chips: state[z.key].map((vo: ValueColumnVO) => ({
        id: vo.id,
        vo,
        aggFunc: vo.aggFunc ?? 'sum',
        showAsValue: vo.showAs ?? '',
        showAs: SHOW_AS.map(([value, key]) => ({ value, label: l.t(key) })),
      })),
      isValues: z.key === 'valueCols',
    }))
  }

  readonly aggregateFns = AGGREGATE_FNS

  private write(next: PivotState) {
    if (this.args.pivot === undefined) applyPivotState(this.args.table, next)
    this.args.onPivotChange?.(next)
  }

  /** Adds a leaf column to a zone. A value aggregates with `sum` at first. */
  private addTo(key: ZoneKey, node: TreeNode) {
    if (node.children.length) return
    const state = this.state
    if (state[key].some(vo => vo.id === node.column.id)) return
    const vo: ColumnVO = columnVO(node.column)
    if (key === 'valueCols') vo.aggFunc = 'sum'
    this.write({ ...state, [key]: [...state[key], vo] })
  }

  remove = (key: ZoneKey, vo: ColumnVO) => {
    const state = this.state
    this.write({ ...state, [key]: state[key].filter(c => c.id !== vo.id) })
  }

  setAggregate = (vo: ColumnVO, aggFunc: string) => {
    const state = this.state
    this.write({
      ...state,
      valueCols: state.valueCols.map(c => (c.id === vo.id ? { ...c, aggFunc } : c)),
    })
  }

  setShowAs = (vo: ColumnVO, mode: string) => {
    const value = mode as UiShowValuesAs | ''
    const state = this.state
    this.write({
      ...state,
      valueCols: state.valueCols.map(c => {
        if (c.id !== vo.id) return c
        const next: ValueColumnVO = { ...c }
        // No calculation: the key is not in the state.
        if (value) next.showAs = value
        else delete next.showAs
        return next
      }),
    })
  }

  /** Alt+ArrowUp and Alt+ArrowDown move a chip in its zone. A select keeps its own keys. */
  onChipKeyDown = (key: ZoneKey, vo: ColumnVO, event: KeyboardEvent) => {
    const delta = event.key === 'ArrowUp' ? -1 : event.key === 'ArrowDown' ? 1 : 0
    if (!event.altKey || !delta || (event.target as Element).tagName === 'SELECT') return
    event.preventDefault()
    const state = this.state
    const list = [...state[key]]
    const at = list.findIndex(c => c.id === vo.id)
    const to = at + delta
    if (to >= 0 && to < list.length) {
      list.splice(to, 0, ...list.splice(at, 1))
      this.write({ ...state, [key]: list })
    }
    // The zones render again: find the chip from the panel, after the render.
    const panel = (event.currentTarget as Element).closest('.lt-columns-panel')!
    const zone = ZONES.find(z => z.key === key)!.zone
    const find = () =>
      panel.querySelector<HTMLElement>(
        `[data-zone="${zone}"] [data-chip-id="${CSS.escape(vo.id)}"]`,
      )
    void renderSettled().then(() => find()?.focus())
  }

  setPivotMode = (checked: CheckedState) => {
    this.write({ ...this.state, pivotMode: checked === true })
  }

  private leafColumn(id: string) {
    return this.args.table.getColumn?.(id)
  }

  private checked(node: TreeNode): 'true' | 'false' | 'mixed' {
    const visible = node.leaves.filter(id => this.leafColumn(id)?.getIsVisible?.() ?? true).length
    return visible === 0 ? 'false' : visible === node.leaves.length ? 'true' : 'mixed'
  }

  private toggle(node: TreeNode) {
    const show = this.checked(node) !== 'true'
    for (const id of node.leaves) this.leafColumn(id)?.toggleVisibility?.(show)
  }

  /** Moves the leaves of `node` before (or after) the leaves of `target`. */
  private move(node: TreeNode, target: TreeNode, after: boolean) {
    if (node === target || target.leaves.some(id => node.leaves.includes(id))) return
    const rest = this.leafOrder.filter(id => !node.leaves.includes(id))
    const anchor = after ? target.leaves[target.leaves.length - 1]! : target.leaves[0]!
    rest.splice(rest.indexOf(anchor) + (after ? 1 : 0), 0, ...node.leaves)
    this.args.table.setColumnOrder?.(rest)
  }

  private focus(tree: Element, id: string) {
    this.activeId = id
    const find = () =>
      tree.querySelector<HTMLElement>(`[role="treeitem"][data-column-id="${CSS.escape(id)}"]`)
    find()?.focus()
    // A reorder moves the element, and a moved element loses the focus: focus it again.
    void renderSettled().then(() => find()?.focus())
  }

  onClick = (node: TreeNode, event: MouseEvent) => {
    this.activeId = node.column.id
    if ((event.target as Element).closest('.lt-columns-label, .lt-columns-check')) this.toggle(node)
  }

  onKeyDown = (node: TreeNode, event: KeyboardEvent) => {
    const tree = (event.currentTarget as Element).closest('[role="tree"]')!
    const items = this.items
    const id = node.column.id
    const index = items.findIndex(n => n.column.id === id)
    const siblings = node.parent ? node.parent.children : this.roots
    const at = siblings.findIndex(n => n.column.id === id)
    let handled = true
    const zone = zoneKey(event)
    if (zone) {
      if (zone === 'rowGroupCols' || this.hasPivot) this.addTo(zone, node)
    } else if (event.altKey && event.key === 'ArrowDown') {
      const next = siblings[at + 1]
      if (next) this.move(node, next, true)
      this.focus(tree, id)
    } else if (event.altKey && event.key === 'ArrowUp') {
      const prev = siblings[at - 1]
      if (prev) this.move(node, prev, false)
      this.focus(tree, id)
    } else if (event.key === 'ArrowDown') {
      const next = items[index + 1]
      if (next) this.focus(tree, next.column.id)
    } else if (event.key === 'ArrowUp') {
      const prev = items[index - 1]
      if (prev) this.focus(tree, prev.column.id)
    } else if (event.key === 'Home') {
      this.focus(tree, items[0]!.column.id)
    } else if (event.key === 'End') {
      this.focus(tree, items[items.length - 1]!.column.id)
    } else if (event.key === 'ArrowRight' && node.children.length) {
      if (this.collapsed.has(id)) this.setCollapsed(id, false)
      else this.focus(tree, node.children[0]!.column.id)
    } else if (event.key === 'ArrowLeft') {
      if (node.children.length && !this.collapsed.has(id)) this.setCollapsed(id, true)
      else if (node.parent) this.focus(tree, node.parent.column.id)
    } else if (event.key === ' ' || event.key === 'Enter') {
      this.toggle(node)
    } else {
      handled = false
    }
    if (handled) event.preventDefault()
  }

  private setCollapsed(id: string, collapsed: boolean) {
    const next = new Set(this.collapsed)
    if (collapsed) next.add(id)
    else next.delete(id)
    this.collapsed = next
  }

  onDragStart = (node: TreeNode, event: DragEvent) => {
    this.dragId = node.column.id
    event.dataTransfer?.setData(DRAG_TYPE, node.column.id)
  }

  /** Allows a drop. */
  onDragOver = (event: DragEvent) => event.preventDefault()

  private dragged(): TreeNode | undefined {
    return this.items.find(n => n.column.id === this.dragId)
  }

  onDrop = (target: TreeNode, event: DragEvent) => {
    event.preventDefault()
    const node = this.dragged()
    if (node) this.move(node, target, false)
    this.dragId = undefined
  }

  onDropZone = (key: ZoneKey, event: DragEvent) => {
    event.preventDefault()
    const node = this.dragged()
    this.dragId = undefined
    if (node) this.addTo(key, node)
  }

  <template>
    <div
      class='lt-columns-panel'
      role='group'
      aria-label={{this.l.t 'ui.columnsPanel.label'}}
      ...attributes
    >
      <div class='lt-columns-tree' role='tree' aria-label={{this.l.t 'ui.columnsPanel.tree'}}>
        {{#each this.rows key='id' as |row|}}
          <div
            class='lt-columns-item'
            role='treeitem'
            aria-level={{row.node.level}}
            aria-checked={{row.checked}}
            aria-expanded={{row.expanded}}
            tabindex={{row.tabindex}}
            draggable='true'
            aria-keyshortcuts={{this.keyShortcuts}}
            data-column-id={{row.id}}
            {{on 'click' (partial this.onClick row.node)}}
            {{on 'keydown' (partial this.onKeyDown row.node)}}
            {{on 'dragstart' (partial this.onDragStart row.node)}}
            {{on 'dragover' this.onDragOver}}
            {{on 'drop' (partial this.onDrop row.node)}}
          >
            <Checkbox
              class='lt-columns-check'
              @as='span'
              @checked={{checkState row.checked}}
              @indeterminateIcon={{Minus}}
              aria-hidden='true'
            />
            <span class='lt-columns-label'>{{row.label}}</span>
          </div>
        {{/each}}
      </div>
      {{#if this.hasPivot}}
        <label class='lt-pivot-mode'>
          <Checkbox
            @checked={{this.state.pivotMode}}
            @onCheckedChange={{this.setPivotMode}}
            aria-label={{this.l.t 'ui.columnsPanel.pivotMode'}}
          />
          <span aria-hidden='true'>{{this.l.t 'ui.columnsPanel.pivotMode'}}</span>
        </label>
      {{/if}}
      {{#each this.zones key='key' as |zone|}}
        <div
          class='lt-drop-zone'
          role='group'
          aria-label={{zone.label}}
          data-zone={{zone.zone}}
          {{on 'dragover' this.onDragOver}}
          {{on 'drop' (partial this.onDropZone zone.key)}}
        >
          <span class='lt-drop-zone-title' aria-hidden='true'>{{zone.label}}</span>
          {{#each zone.chips key='id' as |chip|}}
            <span
              class='lt-drop-chip'
              role='group'
              aria-label={{chip.vo.displayName}}
              tabindex='0'
              aria-keyshortcuts='Alt+ArrowUp Alt+ArrowDown'
              data-chip-id={{chip.id}}
              {{asBadge variant='secondary'}}
              {{on 'keydown' (partial this.onChipKeyDown zone.key chip.vo)}}
            >
              {{chip.vo.displayName}}
              {{#if zone.isValues}}
                <NativeSelect
                  @size='sm'
                  @value={{chip.aggFunc}}
                  @onValueChange={{partial this.setAggregate chip.vo}}
                  aria-label={{this.l.t 'ui.columnsPanel.aggregateOf' column=chip.vo.displayName}}
                  as |s|
                >
                  {{#each this.aggregateFns as |aggFn|}}
                    <s.Option @value={{aggFn}}>{{aggFn}}</s.Option>
                  {{/each}}
                </NativeSelect>
                <NativeSelect
                  @size='sm'
                  @value={{chip.showAsValue}}
                  @onValueChange={{partial this.setShowAs chip.vo}}
                  aria-label={{this.l.t 'ui.columnsPanel.showAs' column=chip.vo.displayName}}
                  as |s|
                >
                  {{#each chip.showAs as |m|}}
                    <s.Option @value={{m.value}}>{{m.label}}</s.Option>
                  {{/each}}
                </NativeSelect>
              {{/if}}
              <Button
                @variant='ghost'
                @size='icon-xs'
                type='button'
                aria-label={{this.l.t 'ui.columnsPanel.remove' column=chip.vo.displayName}}
                {{on 'click' (partial this.remove zone.key chip.vo)}}
              ><Icon @icon={{X}} /></Button>
            </span>
          {{else}}
            <span class='lt-drop-zone-hint'>{{zone.hint}}</span>
          {{/each}}
        </div>
      {{/each}}
    </div>
  </template>
}
