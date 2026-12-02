// The column menu: a Joinery dropdown menu (APG menu button) with sort, pin, group by, hide and
// filter. "Filter…" opens the column's filter UI in a Joinery popover (a non-modal dialog),
// anchored at the same button. In a grid, "Autosize this column" and "Autosize all columns" size
// the columns to their rendered content, with the grid's own auto-size.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { guidFor } from '@ember/object/internals'
import { EllipsisVertical } from 'lucide'
import { asButton } from '@ember-joinery/ember/components/button'
import DropdownMenu from '@ember-joinery/ember/components/dropdown-menu'
import Icon from '@ember-joinery/ember/components/icon'
import Popover from '@ember-joinery/ember/components/popover'
import { ColumnFilter } from './filter/column-filter.gts'
import { headerText } from './types.ts'
import type { UiColumn } from './types.ts'
import { localeOf } from './locale.ts'
import type { LocaleArgs } from './locale.ts'

export interface ColumnMenuSignature {
  Args: LocaleArgs & {
    column: UiColumn
    /** In a grid cell: the button is not a tab stop (the grid has one tab stop). */
    inGrid?: boolean
  }
}

export class ColumnMenu extends Component<ColumnMenuSignature> {
  @tracked filterOpen = false

  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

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

  /** A column that can resize. In a grid, its header has a separator. */
  get canAutoSize() {
    const column = this.args.column as UiColumn & { getCanResize?(): boolean }
    return (this.args.inGrid ?? false) && (column.getCanResize?.() ?? false)
  }

  get canFilter() {
    return !!this.args.column.setFilterValue
  }

  get groupLabel() {
    return this.l.t('ui.columnMenu.groupBy', { column: this.name })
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

  /** Marks the button, so the menu can find its header cell and its grid. */
  readonly menuId = guidFor(this)

  // shortcut: the grid gives its header slot only the column, so the menu sizes a column with a
  // double click on the separator, which calls `autoSizeColumns([id])` of the grid. Give the slot
  // the grid handle (`GridStateHandle.autoSizeColumns`) to call it directly, in one pass.
  private separators(all: boolean): Element[] {
    const button = document.querySelector(`[data-lt-column-menu="${this.menuId}"]`)
    const scope = all ? button?.closest('.lt-grid') : button?.closest('.lt-header-cell')
    if (!scope) return []
    return [...scope.querySelectorAll('.lt-header-cell:not(.lt-group-header) .lt-resize-handle')]
  }

  private autoSize(all: boolean) {
    for (const separator of this.separators(all)) {
      separator.dispatchEvent(new MouseEvent('dblclick', { bubbles: true }))
    }
  }

  autoSizeThis = () => this.autoSize(false)
  autoSizeAll = () => this.autoSize(true)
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
            aria-label={{this.l.t 'ui.columnMenu.trigger' column=this.name}}
            tabindex={{if @inGrid '-1'}}
            data-lt-column-menu={{this.menuId}}
            {{asButton variant='ghost' size='icon-xs'}}
          ><Icon @icon={{EllipsisVertical}} /></m.Trigger>
          <m.Content
            class='lt-menu'
            @align='start'
            @sideOffset={{4}}
            @onCloseAutoFocus={{this.afterMenuClose}}
          >
            {{#if this.canSort}}
              <m.Item @onSelect={{this.sortAsc}}>{{this.l.t 'ui.columnMenu.sortAscending'}}</m.Item>
              <m.Item @onSelect={{this.sortDesc}}>{{this.l.t
                  'ui.columnMenu.sortDescending'
                }}</m.Item>
              <m.Item @onSelect={{this.clearSort}}>{{this.l.t 'ui.columnMenu.clearSort'}}</m.Item>
              <m.Separator />
            {{/if}}
            {{#if this.canPin}}
              <m.Item @onSelect={{this.pinStart}}>{{this.l.t 'ui.columnMenu.pinStart'}}</m.Item>
              <m.Item @onSelect={{this.pinEnd}}>{{this.l.t 'ui.columnMenu.pinEnd'}}</m.Item>
              <m.Item @onSelect={{this.unpin}}>{{this.l.t 'ui.columnMenu.noPin'}}</m.Item>
              <m.Separator />
            {{/if}}
            {{#if this.canAutoSize}}
              <m.Item @onSelect={{this.autoSizeThis}}>{{this.l.t
                  'ui.columnMenu.autoSizeThis'
                }}</m.Item>
              <m.Item @onSelect={{this.autoSizeAll}}>{{this.l.t
                  'ui.columnMenu.autoSizeAll'
                }}</m.Item>
              <m.Separator />
            {{/if}}
            {{#if this.canGroup}}
              <m.CheckboxItem @checked={{this.isGrouped}} @onCheckedChange={{this.toggleGroup}}>
                {{this.groupLabel}}
              </m.CheckboxItem>
            {{/if}}
            {{#if this.canHide}}
              <m.Item @onSelect={{this.hide}}>{{this.l.t 'ui.columnMenu.hide'}}</m.Item>
            {{/if}}
            {{#if this.canFilter}}
              <m.Item @onSelect={{this.openFilter}}>{{this.l.t 'ui.columnMenu.filter'}}</m.Item>
            {{/if}}
          </m.Content>
        </DropdownMenu>
      </p.Anchor>
      <p.Content class='lt-filter-popover' @align='start' @sideOffset={{4}}>
        <p.Title class='lt-filter-title'>{{this.l.t
            'ui.columnMenu.filterTitle'
            column=this.name
          }}</p.Title>
        <ColumnFilter @column={{@column}} @localeText={{@localeText}} @locale={{@locale}} />
      </p.Content>
    </Popover>
  </template>
}
