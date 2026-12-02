// The filter UI of a column, from its `meta.latticeUi.filter`: the set filter or a condition filter.
import type { TOC } from '@ember/component/template-only'
import { ConditionFilter } from './condition-filter.gts'
import { SetFilter } from './set-filter.gts'
import { filterKind } from '../types.ts'
import type { UiColumn } from '../types.ts'

const isSet = (column: UiColumn) => filterKind(column) === 'set'

export const ColumnFilter: TOC<{ Args: { column: UiColumn } }> = <template>
  {{#if (isSet @column)}}
    <SetFilter @column={{@column}} />
  {{else}}
    <ConditionFilter @column={{@column}} />
  {{/if}}
</template>
