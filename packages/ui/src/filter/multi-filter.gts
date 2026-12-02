// The multi filter: a condition filter and a set filter on one column, joined with `and` (or
// `or`). Each part keeps its own node; the column filter is the join of the parts that are set.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import type { FilterNode } from '@ember-lattice/protocol'
import { ConditionFilter } from './condition-filter.gts'
import { SetFilter } from './set-filter.gts'
import { headerText } from '../types.ts'
import type { UiColumn } from '../types.ts'
import { localeOf } from '../locale.ts'
import type { LocaleArgs } from '../locale.ts'

export interface MultiFilterSignature {
  Element: HTMLDivElement
  Args: LocaleArgs & {
    column: UiColumn
    /** How the parts join. Default: `and`. */
    join?: 'and' | 'or'
  }
}

export class MultiFilter extends Component<MultiFilterSignature> {
  @tracked conditionPart: FilterNode | undefined
  @tracked setPart: FilterNode | undefined

  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

  get label() {
    return this.l.t('ui.filter.label', { column: headerText(this.args.column) })
  }

  get conditionLabel() {
    return this.l.t('ui.filter.conditionPart', { column: headerText(this.args.column) })
  }

  get valuesLabel() {
    return this.l.t('ui.filter.valuesPart', { column: headerText(this.args.column) })
  }

  private write() {
    const nodes = [this.conditionPart, this.setPart].filter((n): n is FilterNode => n !== undefined)
    const node =
      nodes.length > 1 ? { op: this.args.join ?? 'and', nodes } : (nodes[0] as FilterNode)
    this.args.column.setFilterValue?.(nodes.length ? node : undefined)
  }

  onCondition = (node: FilterNode | undefined) => {
    this.conditionPart = node
    this.write()
  }

  onSet = (node: FilterNode | undefined) => {
    this.setPart = node
    this.write()
  }

  <template>
    <div class='lt-filter lt-multi-filter' role='group' aria-label={{this.label}} ...attributes>
      <ConditionFilter
        @column={{@column}}
        @kind='text'
        @value={{this.conditionPart}}
        @onChange={{this.onCondition}}
        @localeText={{@localeText}}
        @locale={{@locale}}
        aria-label={{this.conditionLabel}}
      />
      <SetFilter
        @column={{@column}}
        @value={{this.setPart}}
        @onChange={{this.onSet}}
        @localeText={{@localeText}}
        @locale={{@locale}}
        aria-label={{this.valuesLabel}}
      />
    </div>
  </template>
}
