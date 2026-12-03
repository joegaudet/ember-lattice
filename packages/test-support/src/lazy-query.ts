import { describeScope, Query, timeoutFor } from '@harnessed-ts/core'
import type { BoundingBox, Selector, WaitOptions, WaitState } from '@harnessed-ts/core'

/**
 * A query for one target that a harness finds at call time: a cell by its row and column, or
 * a header by its label. Each call finds the target again, so the query stays correct when
 * the grid recycles its rows. When `locate` finds nothing, `count()` is 0 and the reads fail.
 */
export class LazyQuery extends Query {
  readonly #locate: () => Promise<Query | undefined>

  constructor(
    scope: readonly Selector[],
    selector: Selector,
    locate: () => Promise<Query | undefined>,
  ) {
    super(scope, selector)
    this.#locate = locate
  }

  // shortcut: one target only, so `nth()` and `all()` give this query; a list needs a real selector.
  protected override clone(): Query {
    return this
  }

  async #target(): Promise<Query> {
    const found = await this.#locate()
    if (found === undefined) {
      throw new Error(
        `@ember-lattice/test-support: nothing matched ${describeScope(this.scope, this.selector)}`,
      )
    }
    return found
  }

  override async count(): Promise<number> {
    return (await this.#locate()) === undefined ? 0 : 1
  }

  override async isVisible(options?: WaitOptions): Promise<boolean> {
    const found = await this.#locate()
    return found === undefined ? false : found.isVisible(options)
  }

  /** For `visible`, it finds the target again until it is there or the timeout runs out. */
  override async waitFor(state: WaitState, options?: WaitOptions): Promise<void> {
    const deadline = Date.now() + timeoutFor(options?.timeout)
    let found = await this.#locate()
    while (found === undefined && state === 'visible' && Date.now() < deadline) {
      await new Promise(resolve => setTimeout(resolve, 16))
      found = await this.#locate()
    }
    if (found !== undefined) return found.waitFor(state, options)
    if (state === 'visible') await this.#target()
  }

  override async click(options?: WaitOptions) {
    return (await this.#target()).click(options)
  }
  override async fill(value: string, options?: WaitOptions) {
    return (await this.#target()).fill(value, options)
  }
  override async clear(options?: WaitOptions) {
    return (await this.#target()).clear(options)
  }
  override async check(options?: WaitOptions) {
    return (await this.#target()).check(options)
  }
  override async uncheck(options?: WaitOptions) {
    return (await this.#target()).uncheck(options)
  }
  override async selectOption(value: string | string[], options?: WaitOptions) {
    return (await this.#target()).selectOption(value, options)
  }
  override async hover(options?: WaitOptions) {
    return (await this.#target()).hover(options)
  }
  override async focus(options?: WaitOptions) {
    return (await this.#target()).focus(options)
  }
  override async blur(options?: WaitOptions) {
    return (await this.#target()).blur(options)
  }
  override async press(key: string, options?: WaitOptions) {
    return (await this.#target()).press(key, options)
  }
  override async upload(files: File | File[], options?: WaitOptions) {
    return (await this.#target()).upload(files, options)
  }
  override async text(options?: WaitOptions) {
    return (await this.#target()).text(options)
  }
  override async inputValue(options?: WaitOptions) {
    return (await this.#target()).inputValue(options)
  }
  override async attribute(name: string, options?: WaitOptions) {
    return (await this.#target()).attribute(name, options)
  }
  override async isEnabled(options?: WaitOptions) {
    return (await this.#target()).isEnabled(options)
  }
  override async isChecked(options?: WaitOptions) {
    return (await this.#target()).isChecked(options)
  }
  override async selectedOptions(options?: WaitOptions) {
    return (await this.#target()).selectedOptions(options)
  }
  override async boundingBox(options?: WaitOptions): Promise<BoundingBox> {
    return (await this.#target()).boundingBox(options)
  }
}
