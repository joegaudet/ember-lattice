// Header edit: the header label with a rename button, for the header label slot
// (`meta.lattice.headerLabel`, grid contract section 11). A click, Enter or F2 on the button
// opens a text input with the header name in place of the label. Enter calls `meta.latticeUi.onRename` with the new
// name, and Escape closes the input with no change. The app writes the new `columnDef.header`.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { renderSettled } from '@ember/renderer'
import { waitForPromise } from '@ember/test-waiters'
import { Pencil } from 'lucide'
import Button from '@ember-joinery/ember/components/button'
import Icon from '@ember-joinery/ember/components/icon'
import { asInput } from '@ember-joinery/ember/components/input'
import type { LatticeHeaderLabelSignature } from '@ember-lattice/ember'
import { localeOf } from './locale.ts'
import { asUiColumn, headerText } from './types.ts'

const focusOn = (root: Element | null, selector: string) =>
  void waitForPromise(
    renderSettled().then(() => root?.querySelector<HTMLElement>(selector)?.focus()),
  )

export class EditableHeader extends Component<LatticeHeaderLabelSignature> {
  @tracked editing = false
  @tracked draft = ''

  // The header label signature comes from the grid, so this part reads only the owner text.
  get l() {
    return localeOf(this)
  }

  get column() {
    return asUiColumn(this.args.column)
  }

  get name() {
    return this.column ? headerText(this.column) : this.args.label
  }

  open = (event: Event) => {
    this.draft = this.name
    this.editing = true
    focusOn((event.currentTarget as Element).parentElement, 'input')
  }

  onButtonKeyDown = (event: KeyboardEvent) => {
    if (event.key !== 'Enter' && event.key !== 'F2' && event.key !== ' ') return
    // The grid must not get the key: Enter on a header sorts.
    event.preventDefault()
    event.stopPropagation()
    this.open(event)
  }

  /** A blur closes the input with no change. The removal of the input also blurs it, in render. */
  close = () => {
    if (this.editing) this.editing = false
  }

  onInput = (event: Event) => (this.draft = (event.target as HTMLInputElement).value)

  /** The input owns all its keys: the grid must not move the focus or sort. */
  onKeyDown = (event: KeyboardEvent) => {
    event.stopPropagation()
    if (event.key !== 'Enter' && event.key !== 'Escape') return
    event.preventDefault()
    const name = this.draft.trim()
    if (event.key === 'Enter' && name !== '' && name !== this.name) {
      this.column?.columnDef.meta?.latticeUi?.onRename?.(this.args.column.id, name)
    }
    this.editing = false
    focusOn((event.currentTarget as Element).parentElement, 'button')
  }

  <template>
    <span class='lt-header-edit'>
      {{#if this.editing}}
        <input
          class='lt-header-edit-input'
          type='text'
          aria-label={{this.l.t 'ui.headerEdit.input'}}
          value={{this.draft}}
          {{asInput}}
          {{on 'input' this.onInput}}
          {{on 'keydown' this.onKeyDown}}
          {{on 'blur' this.close}}
        />
      {{else}}
        <span class='lt-header-edit-text'>{{@label}}</span>
        <Button
          @variant='ghost'
          @size='icon-xs'
          type='button'
          class='lt-header-edit-button'
          tabindex='-1'
          aria-label={{this.l.t 'ui.headerEdit.rename' column=@label}}
          {{on 'click' this.open}}
          {{on 'keydown' this.onButtonKeyDown}}
        ><Icon @icon={{Pencil}} /></Button>
      {{/if}}
    </span>
  </template>
}
