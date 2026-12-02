// The text, number and date filters: one condition (an op and a value) on one column. The
// filter value is a protocol `FilterNode`.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import type { TOC } from '@ember/component/template-only'
import is from '@sindresorhus/is'
import type { FilterNode, Scalar } from '@ember-lattice/protocol'
import { filterKind, headerText } from '../types.ts'
import type { FilterKind, UiColumn } from '../types.ts'

export type ConditionKind = Exclude<FilterKind, 'set'>

/** The ops of each kind. `notContains` is `not` around `contains`. */
export const CONDITION_OPS: Record<ConditionKind, ReadonlyArray<[op: string, label: string]>> = {
  text: [
    ['contains', 'Contains'],
    ['notContains', 'Does not contain'],
    ['eq', 'Equals'],
    ['ne', 'Does not equal'],
    ['startsWith', 'Starts with'],
    ['endsWith', 'Ends with'],
    ['blank', 'Blank'],
    ['notBlank', 'Not blank'],
  ],
  number: [
    ['eq', 'Equals'],
    ['ne', 'Does not equal'],
    ['lt', 'Less than'],
    ['lte', 'Less than or equal'],
    ['gt', 'Greater than'],
    ['gte', 'Greater than or equal'],
    ['between', 'Between'],
    ['blank', 'Blank'],
    ['notBlank', 'Not blank'],
  ],
  date: [
    ['eq', 'On'],
    ['ne', 'Not on'],
    ['lt', 'Before'],
    ['gt', 'After'],
    ['gte', 'On or after'],
    ['between', 'Between'],
    ['blank', 'Blank'],
    ['notBlank', 'Not blank'],
  ],
}

export interface Condition {
  op: string
  value: string
  to: string
}

const NO_VALUE = new Set(['blank', 'notBlank'])

/** The value of an input, in the type of the column. `undefined` when it is not complete. */
export function parseValue(kind: ConditionKind, text: string): Scalar | undefined {
  if (text.trim() === '') return undefined
  if (kind !== 'number') return text
  const n = Number(text)
  return Number.isFinite(n) ? n : undefined
}

/** The `FilterNode` of a condition, or `undefined` when the condition is not complete. */
export function conditionNode(
  column: string,
  kind: ConditionKind,
  c: Condition,
): FilterNode | undefined {
  if (c.op === 'blank' || c.op === 'notBlank') return { column, op: c.op }
  const value = parseValue(kind, c.value)
  if (value === undefined) return undefined
  if (c.op === 'between') {
    const to = parseValue(kind, c.to)
    return to === undefined ? undefined : { column, op: 'between', value: [value, to] }
  }
  if (c.op === 'notContains') return { op: 'not', node: { column, op: 'contains', value } }
  return { column, op: c.op, value } as FilterNode
}

/** The condition of a `FilterNode`, or `undefined` when the node is not one condition. */
export function nodeCondition(node: unknown): Condition | undefined {
  if (!is.plainObject(node)) return undefined
  const n = node as FilterNode
  if (n.op === 'not') {
    const inner = nodeCondition(n.node)
    return inner?.op === 'contains' ? { ...inner, op: 'notContains' } : undefined
  }
  if (n.op === 'and' || n.op === 'or' || n.op === 'in' || n.op === 'notIn') return undefined
  if (n.op === 'blank' || n.op === 'notBlank') return { op: n.op, value: '', to: '' }
  if (n.op === 'between' || n.op === 'inRange') {
    return { op: 'between', value: String(n.value[0]), to: String(n.value[1]) }
  }
  return 'value' in n ? { op: n.op, value: String(n.value), to: '' } : undefined
}

export interface ConditionFilterSignature {
  Element: HTMLDivElement
  Args: {
    column: UiColumn
    /** Default: the column's `meta.latticeUi.filter`. */
    kind?: ConditionKind
    /** With `@onChange`: the filter value. Else the column filter value is used. */
    value?: FilterNode
    onChange?: (node: FilterNode | undefined) => void
  }
}

/** A filter of one kind: the args of `ConditionFilter` with no `@kind`. */
export interface KindFilterSignature {
  Element: HTMLDivElement
  Args: Omit<ConditionFilterSignature['Args'], 'kind'>
}

export class ConditionFilter extends Component<ConditionFilterSignature> {
  // The local condition keeps an incomplete input (for example a range with one end).
  @tracked private local: Condition | undefined

  get kind(): ConditionKind {
    const kind = this.args.kind ?? filterKind(this.args.column)
    return kind === 'set' ? 'text' : kind
  }

  get ops() {
    return CONDITION_OPS[this.kind]
  }

  get current(): FilterNode | undefined {
    return this.args.onChange
      ? this.args.value
      : (this.args.column.getFilterValue?.() as FilterNode | undefined)
  }

  get condition(): Condition {
    return this.local ?? nodeCondition(this.current) ?? { op: this.ops[0]![0], value: '', to: '' }
  }

  get options() {
    const op = this.condition.op
    return this.ops.map(([value, label]) => ({ value, label, selected: value === op }))
  }

  get hasValue() {
    return !NO_VALUE.has(this.condition.op)
  }

  get isRange() {
    return this.condition.op === 'between'
  }

  get inputType() {
    return this.kind === 'number' ? 'number' : this.kind === 'date' ? 'date' : 'text'
  }

  get label() {
    return `Filter ${headerText(this.args.column)}`
  }

  private write(next: Condition) {
    this.local = next
    const node = conditionNode(this.args.column.id, this.kind, next)
    if (this.args.onChange) this.args.onChange(node)
    else this.args.column.setFilterValue?.(node)
  }

  onOp = (event: Event) => {
    this.write({ ...this.condition, op: (event.target as HTMLSelectElement).value })
  }

  onValue = (event: Event) => {
    this.write({ ...this.condition, value: (event.target as HTMLInputElement).value })
  }

  onTo = (event: Event) => {
    this.write({ ...this.condition, to: (event.target as HTMLInputElement).value })
  }

  <template>
    <div class='lt-filter lt-condition-filter' role='group' aria-label={{this.label}} ...attributes>
      <select class='lt-filter-op' aria-label='Condition' {{on 'change' this.onOp}}>
        {{#each this.options as |o|}}
          <option value={{o.value}} selected={{o.selected}}>{{o.label}}</option>
        {{/each}}
      </select>
      {{#if this.hasValue}}
        <input
          class='lt-filter-value'
          type={{this.inputType}}
          aria-label='Filter value'
          value={{this.condition.value}}
          {{on 'input' this.onValue}}
        />
        {{#if this.isRange}}
          <input
            class='lt-filter-value'
            type={{this.inputType}}
            aria-label='Filter value to'
            value={{this.condition.to}}
            {{on 'input' this.onTo}}
          />
        {{/if}}
      {{/if}}
    </div>
  </template>
}

export const TextFilter: TOC<KindFilterSignature> = <template>
  <ConditionFilter
    @column={{@column}}
    @kind='text'
    @value={{@value}}
    @onChange={{@onChange}}
    ...attributes
  />
</template>

export const NumberFilter: TOC<KindFilterSignature> = <template>
  <ConditionFilter
    @column={{@column}}
    @kind='number'
    @value={{@value}}
    @onChange={{@onChange}}
    ...attributes
  />
</template>

export const DateFilter: TOC<KindFilterSignature> = <template>
  <ConditionFilter
    @column={{@column}}
    @kind='date'
    @value={{@value}}
    @onChange={{@onChange}}
    ...attributes
  />
</template>
