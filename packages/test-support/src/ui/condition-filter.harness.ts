import { ByLabel, ByRole, ComponentHarness, createQuery, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Query, Selector } from '@harnessed-ts/core'
import { scopeOf } from './dom.ts'
import type { Parent } from './dom.ts'

/**
 * A condition filter (`role=group`, "Filter {column}"): the text, number, date and BigInt
 * filters, and the filter of a typed column (`meta.columnType`). It has an op select and one or
 * two value inputs. Use `ConditionFilterHarness.named(env, 'Amount', parent)`.
 */
@Harness({ host: role('group') })
export class ConditionFilterHarness extends ComponentHarness {
  @ByRole('combobox', { name: 'Condition' }) private accessor opSelect!: Query
  @ByLabel('Filter value') private accessor valueInput!: Query
  @ByLabel('Filter value to') private accessor toInput!: Query

  /** The filter of the column with this header text. */
  static named<T extends ConditionFilterHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    column: string,
    parent: Parent = [],
  ): T {
    const parentScope = scopeOf(parent)
    const filter = new this(env, parentScope)
    filter._scope = [...parentScope, role('group', { name: `Filter ${column}` })]
    return filter
  }

  /** The op values (`eq`, `between`, ...), in order. */
  async ops(): Promise<string[]> {
    return this.#options().map(async option => (await option.attribute('value')) ?? '')
  }

  /** The op labels ("Equals", "Between", ...), in order. */
  async opLabels(): Promise<string[]> {
    return this.#options().map(option => option.text())
  }

  /** The selected op value. */
  async op(): Promise<string> {
    return (await this.opSelect.selectedOptions())[0] ?? ''
  }

  async chooseOp(op: string): Promise<void> {
    await this.opSelect.selectOption(op)
  }

  async value(): Promise<string> {
    return this.valueInput.inputValue()
  }

  /** Types the value. An empty text removes the filter. */
  async enter(value: string): Promise<void> {
    await this.valueInput.fill(value)
  }

  /** Types the end of a `between` range. */
  async enterTo(value: string): Promise<void> {
    await this.toInput.fill(value)
  }

  /** False for an op with no value (`blank`, `notBlank`). */
  async hasValueInput(): Promise<boolean> {
    return (await this.valueInput.count()) > 0
  }

  /** True when the op is `between`, so there is a second input. */
  async hasRange(): Promise<boolean> {
    return (await this.toInput.count()) > 0
  }

  /** The `type` of the value input: `number`, `date`, or `text` (BigInt and typed columns). */
  async inputType(): Promise<string | null> {
    return this.valueInput.attribute('type')
  }

  /** The `inputmode` of the value input: `numeric` for BigInt, `decimal` for number. */
  async inputMode(): Promise<string | null> {
    return this.valueInput.attribute('inputmode')
  }

  /** True when the value text does not read as a value (`aria-invalid`). */
  async isInvalid(): Promise<boolean> {
    return (await this.valueInput.attribute('aria-invalid')) === 'true'
  }

  #options(): Query {
    return createQuery(
      this._env,
      [...this._scope, role('combobox', { name: 'Condition' })],
      role('option'),
    )
  }
}
