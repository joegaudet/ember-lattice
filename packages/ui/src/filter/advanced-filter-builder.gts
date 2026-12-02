// The advanced filter builder: AND and OR groups of conditions, nested up to 3 deep. "Apply"
// writes a protocol `FilterNode` to the table (`setAdvancedFilter`) and calls `@onApply`.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import type { FilterNode } from '@ember-lattice/protocol'
import { CONDITION_OPS, conditionNode } from './condition-filter.gts'
import type { ConditionKind } from './condition-filter.gts'
import { setAdvancedFilter } from './filter-fns.ts'
import { filterKind, headerText } from '../types.ts'
import type { UiColumn, UiTable } from '../types.ts'

/** The deepest group level. The root group is level 1. */
export const MAX_DEPTH = 3

export class BuilderCondition {
  readonly kind = 'condition'
  @tracked column = ''
  @tracked op = ''
  @tracked value = ''
  @tracked to = ''
}

export class BuilderGroup {
  readonly kind = 'group'
  @tracked join: 'and' | 'or' = 'and'
  @tracked children: Array<BuilderGroup | BuilderCondition> = []
}

const conditionKind = (column: UiColumn | undefined): ConditionKind => {
  const kind = column ? filterKind(column) : 'text'
  return kind === 'set' ? 'text' : kind
}

/** The `FilterNode` of a group. Incomplete conditions and empty groups are left out. */
export function builderNode(
  group: BuilderGroup,
  columnOf: (id: string) => UiColumn | undefined,
): FilterNode | null {
  const nodes: FilterNode[] = []
  for (const child of group.children) {
    const node =
      child.kind === 'group'
        ? builderNode(child, columnOf)
        : conditionNode(child.column, conditionKind(columnOf(child.column)), child)
    if (node) nodes.push(node)
  }
  return nodes.length ? { op: group.join, nodes } : null
}

const isAnd = (join: string) => join === 'and'
const inc = (n: number) => n + 1
const asGroup = (c: BuilderGroup | BuilderCondition) => c as BuilderGroup
const asCondition = (c: BuilderGroup | BuilderCondition) => c as BuilderCondition

interface ConditionSignature {
  Args: {
    condition: BuilderCondition
    path: string
    columns: ReadonlyArray<UiColumn>
    onRemove: () => void
  }
}

class ConditionEditor extends Component<ConditionSignature> {
  get column() {
    return this.args.columns.find(c => c.id === this.args.condition.column)
  }

  get kind() {
    return conditionKind(this.column)
  }

  get columnOptions() {
    return this.args.columns.map(c => ({
      id: c.id,
      label: headerText(c),
      selected: c.id === this.args.condition.column,
    }))
  }

  get opOptions() {
    return CONDITION_OPS[this.kind].map(([value, label]) => ({
      value,
      label,
      selected: value === this.args.condition.op,
    }))
  }

  get hasValue() {
    return this.args.condition.op !== 'blank' && this.args.condition.op !== 'notBlank'
  }

  get isRange() {
    return this.args.condition.op === 'between'
  }

  get inputType() {
    return this.kind === 'number' ? 'number' : this.kind === 'date' ? 'date' : 'text'
  }

  onColumn = (event: Event) => {
    const c = this.args.condition
    c.column = (event.target as HTMLSelectElement).value
    // A new column kind can have other ops: keep the op only when it is still there.
    if (!CONDITION_OPS[this.kind].some(([op]) => op === c.op))
      c.op = CONDITION_OPS[this.kind][0]![0]
  }

  onOp = (event: Event) => (this.args.condition.op = (event.target as HTMLSelectElement).value)
  onValue = (event: Event) => (this.args.condition.value = (event.target as HTMLInputElement).value)
  onTo = (event: Event) => (this.args.condition.to = (event.target as HTMLInputElement).value)

  <template>
    <div class='lt-af-condition' role='group' aria-label='Condition' data-path={{@path}}>
      <select aria-label='Column' {{on 'change' this.onColumn}}>
        {{#each this.columnOptions as |o|}}
          <option value={{o.id}} selected={{o.selected}}>{{o.label}}</option>
        {{/each}}
      </select>
      <select aria-label='Condition' {{on 'change' this.onOp}}>
        {{#each this.opOptions as |o|}}
          <option value={{o.value}} selected={{o.selected}}>{{o.label}}</option>
        {{/each}}
      </select>
      {{#if this.hasValue}}
        <input
          type={{this.inputType}}
          aria-label='Value'
          value={{@condition.value}}
          {{on 'input' this.onValue}}
        />
        {{#if this.isRange}}
          <input
            type={{this.inputType}}
            aria-label='Value to'
            value={{@condition.to}}
            {{on 'input' this.onTo}}
          />
        {{/if}}
      {{/if}}
      <button type='button' aria-label='Remove condition' {{on 'click' @onRemove}}>✕</button>
    </div>
  </template>
}

interface GroupSignature {
  Args: {
    group: BuilderGroup
    path: string
    depth: number
    columns: ReadonlyArray<UiColumn>
    onRemove?: () => void
  }
}

const childPath = (path: string, index: number) =>
  path === 'root' ? String(index) : `${path}.${index}`

class GroupEditor extends Component<GroupSignature> {
  get canNest() {
    return this.args.depth < MAX_DEPTH
  }

  get label() {
    return this.args.depth === 1 ? 'Filter group' : `Group at level ${this.args.depth}`
  }

  get rows() {
    return this.args.group.children.map((child, index) => ({
      child,
      path: childPath(this.args.path, index),
      isGroup: child.kind === 'group',
    }))
  }

  onJoin = (event: Event) => {
    this.args.group.join = (event.target as HTMLSelectElement).value as 'and' | 'or'
  }

  addCondition = () => {
    const c = new BuilderCondition()
    const first = this.args.columns[0]
    c.column = first?.id ?? ''
    c.op = CONDITION_OPS[conditionKind(first)][0]![0]
    this.args.group.children = [...this.args.group.children, c]
  }

  addGroup = () => {
    this.args.group.children = [...this.args.group.children, new BuilderGroup()]
  }

  remove = (child: BuilderGroup | BuilderCondition) => {
    this.args.group.children = this.args.group.children.filter(c => c !== child)
  }

  <template>
    <div class='lt-af-group' role='group' aria-label={{this.label}} data-path={{@path}}>
      <select aria-label='Join' {{on 'change' this.onJoin}}>
        <option value='and' selected={{if (isAnd @group.join) true false}}>All (AND)</option>
        <option value='or' selected={{if (isAnd @group.join) false true}}>Any (OR)</option>
      </select>
      {{#each this.rows as |row|}}
        {{#if row.isGroup}}
          <GroupEditor
            @group={{asGroup row.child}}
            @path={{row.path}}
            @depth={{inc @depth}}
            @columns={{@columns}}
            @onRemove={{fn this.remove row.child}}
          />
        {{else}}
          <ConditionEditor
            @condition={{asCondition row.child}}
            @path={{row.path}}
            @columns={{@columns}}
            @onRemove={{fn this.remove row.child}}
          />
        {{/if}}
      {{/each}}
      <div class='lt-af-actions'>
        <button type='button' data-action='add-condition' {{on 'click' this.addCondition}}>
          Add condition
        </button>
        <button
          type='button'
          data-action='add-group'
          disabled={{if this.canNest false true}}
          {{on 'click' this.addGroup}}
        >
          Add group
        </button>
        {{#if @onRemove}}
          <button type='button' data-action='remove' {{on 'click' @onRemove}}>Remove group</button>
        {{/if}}
      </div>
    </div>
  </template>
}

export interface AdvancedFilterBuilderSignature {
  Element: HTMLFormElement
  Args: {
    table: UiTable
    /** Called with the tree on "Apply", and with `null` on "Clear". */
    onApply?: (node: FilterNode | null) => void
  }
}

export class AdvancedFilterBuilder extends Component<AdvancedFilterBuilderSignature> {
  root = new BuilderGroup()

  get columns() {
    return this.args.table.getAllLeafColumns()
  }

  private columnOf = (id: string) => this.columns.find(c => c.id === id)

  private write(node: FilterNode | null) {
    setAdvancedFilter(this.args.table, node)
    this.args.onApply?.(node)
  }

  apply = (event: Event) => {
    event.preventDefault()
    this.write(builderNode(this.root, this.columnOf))
  }

  clear = () => {
    this.root.children = []
    this.write(null)
  }

  <template>
    <form
      class='lt-advanced-filter'
      aria-label='Advanced filter'
      {{on 'submit' this.apply}}
      ...attributes
    >
      <GroupEditor @group={{this.root}} @path='root' @depth={{1}} @columns={{this.columns}} />
      <div class='lt-af-footer'>
        <button type='submit' data-action='apply'>Apply</button>
        <button type='button' data-action='clear' {{on 'click' this.clear}}>Clear</button>
      </div>
    </form>
  </template>
}
