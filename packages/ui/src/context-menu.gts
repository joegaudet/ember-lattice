// The cell context menu: a Joinery ContextMenu for the `contextMenu` block of the Grid. The Grid
// opens it with a right click, Shift+F10 or the ContextMenu key (APG). It has copy, copy with
// headers, paste, an export slot, pin and group by for the column of the cell.
//
// The menu is the primitive ContextMenu with the parts of the Joinery look (`LOOK`): the styled
// ContextMenu of `@ember-joinery/ember` yields no root, and the Grid must open the menu at a
// point (`openAt`). The `jn-context-menu-*` classes and the `data-slot`s are the ones the styled
// parts render, so `joinery.css` styles the menu.
import { hash as record } from '@ember/helper'
import Component from '@glimmer/component'
import type { TOC } from '@ember/component/template-only'
import { waitForPromise } from '@ember/test-waiters'
import type { WithBoundArgs } from '@glint/template'
import { Check } from 'lucide'
import Icon from '@ember-joinery/ember/components/icon'
import { ContextMenu } from '@ember-joinery/primitives/context-menu'
import type { ContextMenuBlockParams } from '@ember-joinery/primitives/context-menu'
import type { GridContextMenuApi, GridContextTarget } from '@ember-lattice/ember'
import { localeOf } from './locale.ts'
import type { LocaleArgs } from './locale.ts'
import { asUiColumn, headerText } from './types.ts'

const ITEM_CLASS = 'jn-context-menu-item group/context-menu-item'

interface MenuItemSignature {
  Args: {
    part: ContextMenuBlockParams['Item']
    onSelect?: () => void
    disabled?: boolean
  }
  Blocks: { default: [] }
  Element: HTMLElement
}

/** A menu item with the Joinery look. */
const MenuItem: TOC<MenuItemSignature> = <template>
  <@part
    @onSelect={{@onSelect}}
    @disabled={{@disabled}}
    class={{ITEM_CLASS}}
    data-slot='context-menu-item'
    data-variant='default'
    ...attributes
  >{{yield}}</@part>
</template>

/** What the `export` block gets: the menu item, with the Joinery look. */
export interface GridContextMenuParts {
  Item: WithBoundArgs<typeof MenuItem, 'part'>
}

export interface GridContextMenuSignature {
  Args: LocaleArgs & {
    /** The block param of the Grid `contextMenu` block. */
    menu: GridContextMenuApi
  }
  Blocks: {
    /** More items, for example "Export CSV". It gets the menu item. */
    export: [GridContextMenuParts]
  }
}

export class GridContextMenu extends Component<GridContextMenuSignature> {
  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

  get column() {
    const target = this.args.menu.target
    return target ? asUiColumn(target.column) : undefined
  }

  get groupLabel() {
    return this.column ? this.l.t('ui.columnMenu.groupBy', { column: headerText(this.column) }) : ''
  }

  get isGrouped() {
    return this.column?.getIsGrouped?.() ?? false
  }

  /**
   * Opens the Joinery menu at the point of each new request. It is a helper, which runs again
   * when its args change: the UI package has no modifier library. It writes nothing in the render.
   */
  follow = (target: GridContextTarget | null, menu: unknown) => {
    if (target && menu instanceof ContextMenu) {
      void waitForPromise(Promise.resolve().then(() => menu.openAt({ x: target.x, y: target.y })))
    }
    return ''
  }

  get canPin() {
    return this.column?.getCanPin?.() ?? false
  }

  get canGroup() {
    return this.column?.getCanGroup?.() ?? false
  }

  onOpenChange = (open: boolean) => {
    if (!open) this.args.menu.close()
  }

  private write(text: string) {
    void waitForPromise(navigator.clipboard.writeText(text))
  }

  /** A refused copy writes nothing: the grid announces the reason (ADR 0028). */
  private copyWith(withHeaders: boolean) {
    const result = this.args.menu.tryCopyText(withHeaders)
    if ('text' in result) this.write(result.text)
  }

  copy = () => this.copyWith(false)
  copyWithHeaders = () => this.copyWith(true)

  paste = () => {
    const menu = this.args.menu
    void waitForPromise(navigator.clipboard.readText().then(text => menu.pasteText(text)))
  }

  pinStart = () => this.column?.pin?.('start')
  pinEnd = () => this.column?.pin?.('end')
  unpin = () => this.column?.pin?.(false)
  toggleGroup = () => this.column?.toggleGrouping?.()

  <template>
    <ContextMenu @modal={{false}} @onOpenChange={{this.onOpenChange}} as |c|>
      {{this.follow @menu.target c.menu}}
      <c.Content
        class='jn-context-menu-content jn-menu-target lt-menu lt-context-menu'
        data-slot='context-menu-content'
        aria-label={{this.l.t 'ui.contextMenu.label'}}
      >
        <MenuItem @part={{c.Item}} @onSelect={{this.copy}}>{{this.l.t
            'ui.contextMenu.copy'
          }}</MenuItem>
        <MenuItem @part={{c.Item}} @onSelect={{this.copyWithHeaders}}>{{this.l.t
            'ui.contextMenu.copyWithHeaders'
          }}</MenuItem>
        <MenuItem @part={{c.Item}} @onSelect={{this.paste}}>{{this.l.t
            'ui.contextMenu.paste'
          }}</MenuItem>
        {{#if (has-block 'export')}}
          <c.Separator class='jn-context-menu-separator' data-slot='context-menu-separator' />
          {{yield (record Item=(component MenuItem part=c.Item)) to='export'}}
        {{/if}}
        {{#if this.canPin}}
          <c.Separator class='jn-context-menu-separator' data-slot='context-menu-separator' />
          <MenuItem @part={{c.Item}} @onSelect={{this.pinStart}}>{{this.l.t
              'ui.columnMenu.pinStart'
            }}</MenuItem>
          <MenuItem @part={{c.Item}} @onSelect={{this.pinEnd}}>{{this.l.t
              'ui.columnMenu.pinEnd'
            }}</MenuItem>
          <MenuItem @part={{c.Item}} @onSelect={{this.unpin}}>{{this.l.t
              'ui.columnMenu.noPin'
            }}</MenuItem>
        {{/if}}
        {{#if this.canGroup}}
          <c.Separator class='jn-context-menu-separator' data-slot='context-menu-separator' />
          <c.CheckboxItem
            class='jn-context-menu-checkbox-item'
            data-slot='context-menu-checkbox-item'
            @checked={{this.isGrouped}}
            @onCheckedChange={{this.toggleGroup}}
            as |item|
          >
            <span class='jn-context-menu-item-indicator'><item.Indicator><Icon
                  @icon={{Check}}
                /></item.Indicator></span>
            {{this.groupLabel}}
          </c.CheckboxItem>
        {{/if}}
      </c.Content>
    </ContextMenu>
  </template>
}
