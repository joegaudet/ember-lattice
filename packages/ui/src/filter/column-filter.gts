// The filter UI of a column, from its `meta.latticeUi.filter`: the set filter or a condition filter.
// With `@onChange`, the filter is controlled: `@value` is the filter value.
import type { TOC } from '@ember/component/template-only'
import type { FilterNode } from '@ember-lattice/protocol'
import { ConditionFilter } from './condition-filter.gts'
import { SetFilter } from './set-filter.gts'
import { filterKind } from '../types.ts'
import type { UiColumn } from '../types.ts'
import type { LocaleArgs } from '../locale.ts'

const isSet = (column: UiColumn) => filterKind(column) === 'set'

export interface ColumnFilterSignature {
  Args: LocaleArgs & {
    column: UiColumn
    value?: FilterNode
    onChange?: (node: FilterNode | undefined) => void
  }
}

export const ColumnFilter: TOC<ColumnFilterSignature> = <template>
  {{#if (isSet @column)}}
    <SetFilter
      @column={{@column}}
      @value={{@value}}
      @onChange={{@onChange}}
      @localeText={{@localeText}}
      @locale={{@locale}}
    />
  {{else}}
    <ConditionFilter
      @column={{@column}}
      @value={{@value}}
      @onChange={{@onChange}}
      @localeText={{@localeText}}
      @locale={{@locale}}
    />
  {{/if}}
</template>
