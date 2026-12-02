// The cell context menu: a Joinery ContextMenu for the `contextMenu` block of the Grid. The Grid
// opens it with a right click, Shift+F10 or the ContextMenu key (APG). It has copy, copy with
// headers, paste, an export slot, pin and group by for the column of the cell.
import Component from '@glimmer/component'
import { waitForPromise } from '@ember/test-waiters'
import { ContextMenu } from '@ember-joinery/primitives/context-menu'
import type { ContextMenuBlockParams } from '@ember-joinery/primitives/context-menu'
import type { GridContextMenuApi, GridContextTarget } from '@ember-lattice/ember'
import { asUiColumn, headerText } from './types.ts'

export interface GridContextMenuSignature {
  Args: {
    /** The block param of the Grid `contextMenu` block. */
    menu: GridContextMenuApi
  }
  Blocks: {
    /** More items, for example "Export CSV". It gets the Joinery menu parts. */
    export: [ContextMenuBlockParams]
  }
}

export class GridContextMenu extends Component<GridContextMenuSignature> {
  get column() {
    const target = this.args.menu.target
    return target ? asUiColumn(target.column) : undefined
  }

  get groupLabel() {
    return this.column ? `Group by ${headerText(this.column)}` : ''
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

  copy = () => this.write(this.args.menu.copyText(false))
  copyWithHeaders = () => this.write(this.args.menu.copyText(true))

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
      <c.Content class='lt-menu lt-context-menu' aria-label='Cell actions'>
        <c.Item @onSelect={{this.copy}}>Copy</c.Item>
        <c.Item @onSelect={{this.copyWithHeaders}}>Copy with headers</c.Item>
        <c.Item @onSelect={{this.paste}}>Paste</c.Item>
        {{#if (has-block 'export')}}
          <c.Separator />
          {{yield c to='export'}}
        {{/if}}
        {{#if this.canPin}}
          <c.Separator />
          <c.Item @onSelect={{this.pinStart}}>Pin to start</c.Item>
          <c.Item @onSelect={{this.pinEnd}}>Pin to end</c.Item>
          <c.Item @onSelect={{this.unpin}}>No pin</c.Item>
        {{/if}}
        {{#if this.canGroup}}
          <c.Separator />
          <c.CheckboxItem @checked={{this.isGrouped}} @onCheckedChange={{this.toggleGroup}}>
            {{this.groupLabel}}
          </c.CheckboxItem>
        {{/if}}
      </c.Content>
    </ContextMenu>
  </template>
}
