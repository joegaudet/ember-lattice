// The row selection column: a Joinery `Checkbox` in each row.
import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Checkbox } from '@ember-joinery/primitives'
import type { CheckedState } from '@ember-joinery/primitives'
import type { LatticeCellSignature, LatticeColumnMeta } from './types.ts'

class SelectCell extends Component<LatticeCellSignature> {
  get checked() {
    return this.args.row.getIsSelected?.() ?? false
  }

  get disabled() {
    return this.args.row.getCanSelect?.() === false
  }

  onChange = (checked: CheckedState) => this.args.row.toggleSelected?.(checked === true)

  /** The cell is the tab stop: after a click, give it the focus, so the arrow keys work. */
  focusCell = (event: MouseEvent) => {
    if (!(event.currentTarget instanceof Element)) return
    const cell = event.currentTarget.closest('[role="gridcell"]')
    if (cell instanceof HTMLElement) cell.focus()
  }

  <template>
    {{! The cell is the tab stop: the checkbox is not. }}
    <Checkbox
      class='lt-select'
      @checked={{this.checked}}
      @disabled={{this.disabled}}
      @onCheckedChange={{this.onChange}}
      aria-label='Select row'
      tabindex='-1'
      {{on 'click' this.focusCell}}
      as |c|
    >
      <c.Indicator>✓</c.Indicator>
    </Checkbox>
  </template>
}

/** The column def of the selection column. */
export interface SelectionColumnDef {
  id: string
  header: string
  size: number
  enableSorting: false
  enableResizing: false
  meta: { lattice: LatticeColumnMeta }
}

/**
 * A column def for row selection. Put it in the `columns` of the table. The table needs the
 * `rowSelectionFeature`.
 */
export function selectionColumn(
  options: { header?: string; size?: number } = {},
): SelectionColumnDef {
  return {
    id: '__lattice_select',
    header: options.header ?? 'Selected',
    size: options.size ?? 40,
    enableSorting: false,
    enableResizing: false,
    // The checkbox has no local state: it reads the row, so it can reuse a row slot.
    meta: { lattice: { cell: SelectCell, cellKind: 'cheap', align: 'center' } },
  }
}
