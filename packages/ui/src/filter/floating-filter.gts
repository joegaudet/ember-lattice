// The floating filter: one input for a column, for a header row below the column headers. Text
// columns get `contains`. Number and date columns take an op prefix: `= 5`, `>= 5`, `< 2024-01-31`.
// It shows the current column filter, when the filter is one condition.
import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import type { FilterNode } from '@ember-lattice/protocol'
import { conditionNode, nodeCondition } from './condition-filter.gts'
import { filterKind, headerText } from '../types.ts'
import type { UiColumn } from '../types.ts'

const SYMBOLS: ReadonlyArray<[symbol: string, op: string]> = [
  ['>=', 'gte'],
  ['<=', 'lte'],
  ['!=', 'ne'],
  ['=', 'eq'],
  ['>', 'gt'],
  ['<', 'lt'],
]

/** The `FilterNode` of a floating filter text, or `undefined` for an empty or bad text. */
export function parseFloating(column: UiColumn, text: string): FilterNode | undefined {
  const kind = filterKind(column)
  const trimmed = text.trim()
  if (kind === 'text' || kind === 'set') {
    return conditionNode(column.id, 'text', { op: 'contains', value: trimmed, to: '' })
  }
  const [symbol, op] = SYMBOLS.find(([s]) => trimmed.startsWith(s)) ?? ['', 'eq']
  return conditionNode(column.id, kind, { op, value: trimmed.slice(symbol.length), to: '' })
}

/** The text of a filter node, as the floating filter shows it. */
export function floatingText(column: UiColumn, node: unknown): string {
  const c = nodeCondition(node)
  if (!c) return ''
  const kind = filterKind(column)
  if ((kind === 'text' || kind === 'set') && c.op === 'contains') return c.value
  const symbol = SYMBOLS.find(([, op]) => op === c.op)?.[0]
  return symbol ? `${symbol} ${c.value}` : ''
}

export interface FloatingFilterSignature {
  Element: HTMLInputElement
  Args: { column: UiColumn }
}

export class FloatingFilter extends Component<FloatingFilterSignature> {
  get text() {
    return floatingText(this.args.column, this.args.column.getFilterValue?.())
  }

  get label() {
    return `Filter ${headerText(this.args.column)}`
  }

  onInput = (event: Event) => {
    const text = (event.target as HTMLInputElement).value
    this.args.column.setFilterValue?.(parseFloating(this.args.column, text))
  }

  <template>
    <input
      class='lt-floating-filter'
      type='text'
      aria-label={{this.label}}
      value={{this.text}}
      {{on 'input' this.onInput}}
      ...attributes
    />
  </template>
}
