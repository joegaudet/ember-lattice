import { ComponentHarness, createQuery, Harness, label, role } from '@harnessed-ts/core'
import type { EnvConfig, Query, Selector } from '@harnessed-ts/core'
import { pageDocument } from '../in-page.ts'

/** The default accessible name of a row editor: `Edit row 1`, `Edit row 2`, ... */
const EDIT_ROW = /^Edit row \d+$/

/**
 * The row editor of a full-row edit (`rowEdit: true`): a `group` named `Edit row N` with one
 * control for each editable column. Each control has the column header label as its name. Use
 * `RowEditorHarness.named(env, 'Edit row 1')`, or `RowEditorHarness.any(env)` for the open one.
 */
@Harness({ host: role('group', { name: EDIT_ROW }) })
export class RowEditorHarness extends ComponentHarness {
  /** The row editor with this accessible name (`Edit row N`, or the locale text). */
  static named<T extends RowEditorHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    name: string | RegExp,
    parentScope: readonly Selector[] = [],
  ): T {
    const editor = new this(env, parentScope)
    editor._scope = [...parentScope, role('group', { name })]
    return editor
  }

  /** The open row editor, with the default name. */
  static any<T extends RowEditorHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
  ): T {
    return new this(env)
  }

  /** The control of a column, by its name: the column header label. */
  field(name: string): Query {
    return createQuery(this._env, this._scope, label(name))
  }

  /** The names of the controls, in order: one for each editable column. */
  async fieldNames(): Promise<string[]> {
    return [...this.#group().querySelectorAll('.lt-row-editor-field [aria-label]')].map(
      el => el.getAttribute('aria-label') ?? '',
    )
  }

  /** The name of the control with the focus, or null when the focus is not in the row editor. */
  async focusedField(): Promise<string | null> {
    const active = pageDocument().activeElement
    return active && this.#group().contains(active) ? active.getAttribute('aria-label') : null
  }

  /** Types a value into a control. */
  async fill(name: string, value: string): Promise<void> {
    await this.field(name).fill(value)
  }

  /** Presses Enter in a control: the row saves as one undo step. */
  async save(name: string): Promise<void> {
    await this.field(name).press('Enter')
  }

  /** Presses Escape in a control: all fields cancel. */
  async cancel(name: string): Promise<void> {
    await this.field(name).press('Escape')
  }

  /** The text of each error (`role=alert`), in order. */
  async errors(): Promise<string[]> {
    return createQuery(this._env, this._scope, role('alert')).texts()
  }

  #group(): HTMLElement {
    const groups = [...pageDocument().querySelectorAll<HTMLElement>('.lt-row-editor[role="group"]')]
    const host = this._scope.at(-1)
    const name = host?.type === 'role' ? host.options?.name : undefined
    const found = groups.filter(group => {
      const text = group.getAttribute('aria-label') ?? ''
      return name instanceof RegExp ? name.test(text) : name === undefined || text === name
    })
    if (found.length !== 1) {
      throw new Error(`@ember-lattice/test-support: expected 1 row editor, found ${found.length}.`)
    }
    return found[0]!
  }
}
