import { ComponentHarness, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Selector } from '@harnessed-ts/core'
import type { Modifiers } from './grid.harness.ts'

const PREFIX = '@ember-lattice/test-support:'

/**
 * The cell editor of a Lattice grid: `div.lt-editor` in the `.lt-overlay` of the grid (contract
 * section 8). Use `CellEditorHarness.named(env, label)` with the accessible name of the grid (a
 * `grid` or a `treegrid`). It
 * reads only the DOM of the contract. The key presses send DOM events, so they need an in-page
 * driver (`@harnessed-ts/ember`, `@harnessed-ts/dom`).
 */
@Harness({ host: role('grid') })
export class CellEditorHarness extends ComponentHarness {
  /** The editor of the grid with this accessible name (`aria-label`). */
  static named<T extends CellEditorHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    label: string,
    parentScope: readonly Selector[] = [],
  ): T {
    const editor = new this(env, parentScope)
    editor._scope = [...parentScope, role('grid', { name: label })]
    return editor
  }

  /** True when a cell is in edit. */
  async isOpen(): Promise<boolean> {
    return this.#editor() !== null
  }

  /** `cell` (over the cell) or `popup` (under the cell), or null when no cell is in edit. */
  async mode(): Promise<'cell' | 'popup' | null> {
    const mode = this.#editor()?.dataset['ltEditMode']
    return mode === 'cell' || mode === 'popup' ? mode : null
  }

  /** The state of the edit (`data-lt-edit-state`), or null when no cell is in edit. */
  async state(): Promise<string | null> {
    return this.#editor()?.dataset['ltEditState'] ?? null
  }

  /** The text of each validation error (`.lt-editor-error`). */
  async errors(): Promise<string[]> {
    const errors = this.#editor()?.querySelectorAll('.lt-editor-error') ?? []
    return [...errors].map(error => error.textContent?.trim() ?? '')
  }

  /** True when the focus is in the editor. */
  async hasFocus(): Promise<boolean> {
    return this.#editor()?.contains(document.activeElement) ?? false
  }

  /** Presses a key on the element in the editor that has the focus. */
  async press(key: string, modifiers: Modifiers = {}): Promise<void> {
    const target = document.activeElement
    if (!target || !this.#editor()?.contains(target)) {
      throw new Error(`${PREFIX} the focus is not in the cell editor.`)
    }
    for (const type of ['keydown', 'keyup']) {
      target.dispatchEvent(
        new KeyboardEvent(type, {
          key,
          bubbles: true,
          cancelable: true,
          composed: true,
          ...modifiers,
        }),
      )
    }
    await this.self.waitFor('visible')
  }

  /**
   * Types the text into the input in the editor that has the focus: an `input` event with the
   * `insertText` input type, as a key press gives, then `change`.
   */
  async fill(text: string): Promise<void> {
    const target = document.activeElement
    if (!(target instanceof HTMLInputElement) || !this.#editor()?.contains(target)) {
      throw new Error(`${PREFIX} no input in the cell editor has the focus.`)
    }
    target.value = text
    target.dispatchEvent(
      new InputEvent('input', { bubbles: true, inputType: 'insertText', data: text }),
    )
    target.dispatchEvent(new Event('change', { bubbles: true }))
    await this.self.waitFor('visible')
  }

  /**
   * Focuses and clicks the one button, option or input in the editor whose accessible name
   * (`aria-label`, else its text) matches: for example a calendar day, a list item or a star.
   */
  async clickControl(name: string | RegExp): Promise<void> {
    const controls = this.#editor()?.querySelectorAll<HTMLElement>('button, input, [role="option"]')
    const found = [...(controls ?? [])].filter(control => {
      const label = control.getAttribute('aria-label') ?? control.textContent?.trim() ?? ''
      return name instanceof RegExp ? name.test(label) : label === name
    })
    if (found.length !== 1) {
      throw new Error(`${PREFIX} expected 1 control named ${String(name)}, found ${found.length}.`)
    }
    found[0]!.focus()
    found[0]!.click()
    await this.self.waitFor('visible')
  }

  #editor(): HTMLElement | null {
    if (globalThis.document === undefined) {
      throw new Error(`${PREFIX} the cell editor needs an in-page driver (ember or dom).`)
    }
    const host = this._scope.findLast(selector => selector.type === 'role')
    const name = host?.type === 'role' ? host.options?.name : undefined
    const grid = [
      ...document.querySelectorAll<HTMLElement>('[role="grid"], [role="treegrid"]'),
    ].find(element => name === undefined || element.getAttribute('aria-label') === name)
    return (
      grid
        ?.closest('.lt-grid-root')
        ?.querySelector<HTMLElement>(':scope > .lt-overlay > .lt-editor') ?? null
    )
  }
}
