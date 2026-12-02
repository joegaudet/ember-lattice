// The columns tool panel: the APG tree pattern over the column groups. Each item is checked when
// its columns are visible. Drag an item, or press Alt+ArrowUp and Alt+ArrowDown, to reorder.
// Drop a column on the row group zone to group the rows by it.
import Component from '@glimmer/component'
import { cached, tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { renderSettled } from '@ember/renderer'
import { headerText } from './types.ts'
import type { UiColumn, UiTable } from './types.ts'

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
  Args: { table: UiTable }
}

const DRAG_TYPE = 'application/x-lattice-column'

const checkMark = (checked: string) => (checked === 'true' ? '☑' : checked === 'mixed' ? '▣' : '☐')

export class ColumnsPanel extends Component<ColumnsPanelSignature> {
  @tracked collapsed = new Set<string>()
  @tracked activeId: string | undefined
  private dragId: string | undefined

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

  get grouping(): UiColumn[] {
    const ids = this.args.table.atoms.grouping?.get() ?? []
    return ids.map(id => this.args.table.getColumn?.(id)).filter((c): c is UiColumn => !!c)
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
    if ((event.target as Element).closest('.lt-columns-label')) this.toggle(node)
  }

  onKeyDown = (node: TreeNode, event: KeyboardEvent) => {
    const tree = (event.currentTarget as Element).closest('[role="tree"]')!
    const items = this.items
    const id = node.column.id
    const index = items.findIndex(n => n.column.id === id)
    const siblings = node.parent ? node.parent.children : this.roots
    const at = siblings.findIndex(n => n.column.id === id)
    let handled = true
    if (event.altKey && event.key === 'ArrowDown') {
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

  onDropGroup = (event: DragEvent) => {
    event.preventDefault()
    const node = this.dragged()
    this.dragId = undefined
    if (!node || node.children.length) return
    const grouping = this.args.table.atoms.grouping?.get() ?? []
    if (!grouping.includes(node.column.id)) {
      this.args.table.setGrouping?.([...grouping, node.column.id])
    }
  }

  ungroup = (column: UiColumn) => {
    const grouping = this.args.table.atoms.grouping?.get() ?? []
    this.args.table.setGrouping?.(grouping.filter(id => id !== column.id))
  }

  <template>
    <div class='lt-columns-panel' ...attributes>
      <div class='lt-columns-tree' role='tree' aria-label='Columns'>
        {{#each this.rows key='id' as |row|}}
          <div
            class='lt-columns-item'
            role='treeitem'
            aria-level={{row.node.level}}
            aria-checked={{row.checked}}
            aria-expanded={{row.expanded}}
            tabindex={{row.tabindex}}
            draggable='true'
            data-column-id={{row.id}}
            {{on 'click' (fn this.onClick row.node)}}
            {{on 'keydown' (fn this.onKeyDown row.node)}}
            {{on 'dragstart' (fn this.onDragStart row.node)}}
            {{on 'dragover' this.onDragOver}}
            {{on 'drop' (fn this.onDrop row.node)}}
          >
            <span class='lt-columns-check' aria-hidden='true'>{{checkMark row.checked}}</span>
            <span class='lt-columns-label'>{{row.label}}</span>
          </div>
        {{/each}}
      </div>
      <div
        class='lt-drop-zone'
        role='group'
        aria-label='Row groups'
        data-zone='group'
        {{on 'dragover' this.onDragOver}}
        {{on 'drop' this.onDropGroup}}
      >
        <span class='lt-drop-zone-title' aria-hidden='true'>Row groups</span>
        {{#each this.grouping as |column|}}
          <span class='lt-drop-chip'>
            {{headerText column}}
            <button
              type='button'
              aria-label='Remove {{headerText column}}'
              {{on 'click' (fn this.ungroup column)}}
            >✕</button>
          </span>
        {{else}}
          <span class='lt-drop-zone-hint'>Drag a column here to group the rows</span>
        {{/each}}
      </div>
    </div>
  </template>
}
