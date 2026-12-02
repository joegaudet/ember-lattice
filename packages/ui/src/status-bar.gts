// The status bar: the total, filtered and selected row counts, and a block for more panels (for
// example the range aggregates of the editing package).
import Component from '@glimmer/component'
import { localeOf } from './locale.ts'
import type { LocaleArgs } from './locale.ts'
import type { UiTable } from './types.ts'

export interface StatusBarSignature {
  Element: HTMLDivElement
  Args: LocaleArgs & { table: UiTable }
  Blocks: { default: [] }
}

export class StatusBar extends Component<StatusBarSignature> {
  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

  get total() {
    const t = this.args.table
    return (t.getCoreRowModel?.() ?? t.getRowModel()).rows.length
  }

  get filtered() {
    return this.args.table.getFilteredRowModel?.().rows.length ?? this.total
  }

  get isFiltered() {
    return this.filtered !== this.total
  }

  get selected() {
    return Object.values(this.args.table.atoms.rowSelection?.get() ?? {}).filter(Boolean).length
  }

  <template>
    <div
      class='lt-status-bar'
      role='status'
      aria-label={{this.l.t 'ui.statusBar.label'}}
      ...attributes
    >
      <span class='lt-status' data-stat='total'>{{this.l.t
          'ui.statusBar.total'
          count=this.total
        }}</span>
      {{#if this.isFiltered}}
        <span class='lt-status' data-stat='filtered'>{{this.l.t
            'ui.statusBar.filtered'
            count=this.filtered
          }}</span>
      {{/if}}
      {{#if this.selected}}
        <span class='lt-status' data-stat='selected'>{{this.l.t
            'ui.statusBar.selected'
            count=this.selected
          }}</span>
      {{/if}}
      {{yield}}
    </div>
  </template>
}
