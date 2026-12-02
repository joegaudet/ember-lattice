// The group filter (AG Grid "group filter"): the filter of a group column is the filter of one
// of its source columns. With more than one grouped column, a select picks the source column.
// By default the source columns are the grouped columns (the table `grouping` state), and the
// filter is the column filter of the source column. `@setFilter` and `@getFilter` give the filter
// to another owner, for example an engine group filter.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import NativeSelect from '@ember-joinery/ember/components/native-select'
import type { FilterNode } from '@ember-lattice/protocol'
import { ColumnFilter } from './column-filter.gts'
import { headerText } from '../types.ts'
import type { UiColumn, UiTable } from '../types.ts'
import { localeOf } from '../locale.ts'
import type { LocaleArgs } from '../locale.ts'

export interface GroupFilterSignature {
  Element: HTMLDivElement
  Args: LocaleArgs & {
    table: UiTable
    /** The source columns of the group column. Default: the grouped columns. */
    sourceColumns?: () => UiColumn[]
    /** Writes the filter of a source column. Default: the column filter of that column. */
    setFilter?: (columnId: string, value: FilterNode | undefined) => void
    /** Reads the filter of a source column, with `@setFilter`. */
    getFilter?: (columnId: string) => FilterNode | undefined
  }
}

export class GroupFilter extends Component<GroupFilterSignature> {
  @tracked private pickedId: string | undefined

  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

  get sources(): UiColumn[] {
    if (this.args.sourceColumns) return this.args.sourceColumns()
    const table = this.args.table
    return (table.atoms.grouping?.get() ?? [])
      .map(id => table.getColumn?.(id))
      .filter((c): c is UiColumn => !!c)
  }

  /** The selected source column, as a list of one: a new column gets a new filter component. */
  get selected(): UiColumn[] {
    const sources = this.sources
    const column = sources.find(c => c.id === this.pickedId) ?? sources[0]
    return column ? [column] : []
  }

  get selectedId() {
    return this.selected[0]?.id
  }

  get options() {
    return this.sources.map(c => ({ id: c.id, label: headerText(c) }))
  }

  get hasChoice() {
    return this.sources.length > 1
  }

  pick = (id: string) => (this.pickedId = id)

  valueOf = (column: UiColumn) => this.args.getFilter?.(column.id)

  onChangeFor = (column: UiColumn) => {
    const set = this.args.setFilter
    return set ? (node: FilterNode | undefined) => set(column.id, node) : undefined
  }

  <template>
    <div
      class='lt-group-filter'
      role='group'
      aria-label={{this.l.t 'ui.filter.groupFilter'}}
      ...attributes
    >
      {{#if this.hasChoice}}
        <NativeSelect
          @value={{this.selectedId}}
          @onValueChange={{this.pick}}
          aria-label={{this.l.t 'ui.filter.groupFilterColumn'}}
          as |s|
        >
          {{#each this.options as |o|}}
            <s.Option @value={{o.id}}>{{o.label}}</s.Option>
          {{/each}}
        </NativeSelect>
      {{/if}}
      {{#each this.selected key='id' as |column|}}
        <ColumnFilter
          @column={{column}}
          @value={{this.valueOf column}}
          @onChange={{this.onChangeFor column}}
          @localeText={{@localeText}}
          @locale={{@locale}}
        />
      {{/each}}
    </div>
  </template>
}
