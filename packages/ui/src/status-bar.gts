// The status bar: the total, filtered and selected row counts, and a block for more panels (for
// example the range aggregates of the editing package).
import Component from '@glimmer/component'
import type { UiTable } from './types.ts'

export interface StatusBarSignature {
  Element: HTMLDivElement
  Args: { table: UiTable }
  Blocks: { default: [] }
}

export class StatusBar extends Component<StatusBarSignature> {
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
    <div class='lt-status-bar' ...attributes>
      <span class='lt-status' data-stat='total'>Total: {{this.total}}</span>
      {{#if this.isFiltered}}
        <span class='lt-status' data-stat='filtered'>Filtered: {{this.filtered}}</span>
      {{/if}}
      {{#if this.selected}}
        <span class='lt-status' data-stat='selected'>Selected: {{this.selected}}</span>
      {{/if}}
      {{yield}}
    </div>
  </template>
}
