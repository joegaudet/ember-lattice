// The column menu: a Joinery dropdown menu (APG menu button) with sort, pin, group by, hide and
// filter. "Filter…" opens the column's filter UI in a Joinery popover (a non-modal dialog),
// anchored at the same button. The engine has no autosize, so the menu has no autosize item.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { DropdownMenu } from '@ember-joinery/primitives/dropdown-menu'
import { Popover } from '@ember-joinery/primitives/popover'
import { ColumnFilter } from './filter/column-filter.gts'
import { headerText } from './types.ts'
import type { UiColumn } from './types.ts'

export interface ColumnMenuSignature {
  Args: {
    column: UiColumn
    /** In a grid cell: the button is not a tab stop (the grid has one tab stop). */
    inGrid?: boolean
  }
}

export class ColumnMenu extends Component<ColumnMenuSignature> {
  @tracked filterOpen = false

  get name() {
    return headerText(this.args.column)
  }

  get canSort() {
    return this.args.column.getCanSort?.() ?? false
  }

  get canPin() {
    return this.args.column.getCanPin?.() ?? false
  }

  get canGroup() {
    return this.args.column.getCanGroup?.() ?? false
  }

  get canHide() {
    return this.args.column.getCanHide?.() ?? false
  }

  get canFilter() {
    return !!this.args.column.setFilterValue
  }

  get groupLabel() {
    return `Group by ${this.name}`
  }

  get isGrouped() {
    return this.args.column.getIsGrouped?.() ?? false
  }

  sortAsc = () => this.args.column.toggleSorting?.(false)
  sortDesc = () => this.args.column.toggleSorting?.(true)
  clearSort = () => this.args.column.clearSorting?.()
  pinStart = () => this.args.column.pin?.('start')
  pinEnd = () => this.args.column.pin?.('end')
  unpin = () => this.args.column.pin?.(false)
  toggleGroup = () => this.args.column.toggleGrouping?.()
  hide = () => this.args.column.toggleVisibility?.(false)
  private filterNext = false

  // The menu gives the focus back to its button as it closes; a popover opened before that
  // closes on the focus outside. So open it when the menu has closed, and keep the focus.
  openFilter = () => (this.filterNext = true)

  afterMenuClose = (event: Event) => {
    if (!this.filterNext) return
    this.filterNext = false
    event.preventDefault()
    this.filterOpen = true
  }
  setFilterOpen = (open: boolean) => (this.filterOpen = open)

  <template>
    <Popover @open={{this.filterOpen}} @onOpenChange={{this.setFilterOpen}} as |p|>
      <p.Anchor class='lt-column-menu'>
        <DropdownMenu @modal={{false}} as |m|>
          <m.Trigger
            class='lt-column-menu-trigger'
            aria-label='{{this.name}} column menu'
            tabindex={{if @inGrid '-1'}}
          >
            ⋮
          </m.Trigger>
          <m.Content
            class='lt-menu'
            @align='start'
            @sideOffset={{4}}
            @onCloseAutoFocus={{this.afterMenuClose}}
          >
            {{#if this.canSort}}
              <m.Item @onSelect={{this.sortAsc}}>Sort ascending</m.Item>
              <m.Item @onSelect={{this.sortDesc}}>Sort descending</m.Item>
              <m.Item @onSelect={{this.clearSort}}>Clear sort</m.Item>
              <m.Separator />
            {{/if}}
            {{#if this.canPin}}
              <m.Item @onSelect={{this.pinStart}}>Pin to start</m.Item>
              <m.Item @onSelect={{this.pinEnd}}>Pin to end</m.Item>
              <m.Item @onSelect={{this.unpin}}>No pin</m.Item>
              <m.Separator />
            {{/if}}
            {{#if this.canGroup}}
              <m.CheckboxItem @checked={{this.isGrouped}} @onCheckedChange={{this.toggleGroup}}>
                {{this.groupLabel}}
              </m.CheckboxItem>
            {{/if}}
            {{#if this.canHide}}
              <m.Item @onSelect={{this.hide}}>Hide column</m.Item>
            {{/if}}
            {{#if this.canFilter}}
              <m.Item @onSelect={{this.openFilter}}>Filter…</m.Item>
            {{/if}}
          </m.Content>
        </DropdownMenu>
      </p.Anchor>
      <p.Content class='lt-filter-popover' @align='start' @sideOffset={{4}}>
        <p.Title class='lt-filter-title'>Filter {{this.name}}</p.Title>
        <ColumnFilter @column={{@column}} />
      </p.Content>
    </Popover>
  </template>
}
