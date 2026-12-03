import { ComponentHarness, createQuery, Harness, label, role } from '@harnessed-ts/core'
import type { EnvConfig, Query, Selector } from '@harnessed-ts/core'
import { focused, page, PREFIX, scopeOf, sendKey } from './dom.ts'
import type { Parent } from './dom.ts'

/**
 * The editable header label: the label, a rename button ("Rename {column}") and, while it
 * edits, a text input ("Column name"). Give the grid harness as the parent:
 * `EditableHeaderHarness.named(env, 'Name', grid)`.
 */
@Harness({ host: role('button') })
export class EditableHeaderHarness extends ComponentHarness {
  #column = ''

  /** The editable header of the column with this name. */
  static named<T extends EditableHeaderHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    column: string,
    parent: Parent = [],
  ): T {
    const parentScope = scopeOf(parent)
    const header = new this(env, parentScope)
    header._scope = [...parentScope, role('button', { name: `Rename ${column}` })]
    ;(header as EditableHeaderHarness).#column = column
    return header
  }

  #input(): Query {
    return createQuery(this._env, this._parentScope, label('Column name'))
  }

  #button(): HTMLElement | undefined {
    return [...page().querySelectorAll<HTMLElement>('button')].find(
      el => el.getAttribute('aria-label') === `Rename ${this.#column}`,
    )
  }

  /** False when the rename button is not a tab stop (`tabindex=-1`): the grid has one. */
  async isTabStop(): Promise<boolean> {
    return (await this.self.attribute('tabindex')) !== '-1'
  }

  /** True while the input shows in place of the label. */
  async isEditing(): Promise<boolean> {
    return (await this.#input().count()) > 0
  }

  /**
   * The label text in the header label part, or `null` while it edits. It is `null` also when
   * the label is not in the header label part (`.lt-header-label`, grid contract section 11).
   */
  async label(): Promise<string | null> {
    const button = this.#button()
    const text = button?.closest('.lt-header-label')?.querySelector('.lt-header-edit-text')
    return text ? (text.textContent ?? '').trim() : null
  }

  /** True when the header of the column has a header slot (`.lt-header-slot`). */
  async hasHeaderSlot(): Promise<boolean> {
    const header = this.#button()?.closest('[role="columnheader"]')
    return header?.querySelector('.lt-header-slot') != null
  }

  /** Clicks the rename button: the input opens with the name. */
  async open(): Promise<void> {
    await this.self.click()
  }

  /** Focuses the rename button and presses a key on it (Enter, F2 or Space) in the page. */
  async openWithKey(key: 'Enter' | 'F2' | ' '): Promise<void> {
    await this.self.focus()
    const button = focused()
    if (button === null) throw new Error(`${PREFIX} the rename button took no focus.`)
    sendKey(button, key)
    await this.#input().waitFor('visible')
  }

  /** The text in the input. */
  async draft(): Promise<string> {
    return this.#input().inputValue()
  }

  /** Types a new name in the input. */
  async type(name: string): Promise<void> {
    await this.#input().fill(name)
  }

  /** Enter in the input: it renames when the name is new and not empty. */
  async commit(): Promise<void> {
    await this.#keyInInput('Enter')
  }

  /** Escape in the input: it closes with no change. */
  async cancel(): Promise<void> {
    await this.#keyInInput('Escape')
  }

  /** True when the input has the focus (in-page only). */
  async isInputFocused(): Promise<boolean> {
    return focused()?.getAttribute('aria-label') === 'Column name'
  }

  /** True when the rename button has the focus (in-page only). */
  async isButtonFocused(): Promise<boolean> {
    return focused()?.getAttribute('aria-label') === `Rename ${this.#column}`
  }

  async #keyInInput(key: string): Promise<void> {
    await this.#input().focus()
    const input = focused()
    if (input === null) throw new Error(`${PREFIX} the input took no focus.`)
    sendKey(input, key)
    await this.self.waitFor('visible')
  }
}
