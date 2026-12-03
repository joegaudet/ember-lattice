import { ByRole, ComponentHarness, Harness, role } from '@harnessed-ts/core'
import type { Query } from '@harnessed-ts/core'
import { elementWithRole, focused, sendKey } from './dom.ts'

/**
 * The find bar (`role=search`): the find input, the match count (`role=status`), and the
 * previous and next buttons. The marks in the grid are on the cells: read them with
 * `GridHarness.cell(row, column).findMatch()`.
 */
@Harness({ host: role('search') })
export class FindBarHarness extends ComponentHarness {
  @ByRole('searchbox') private accessor input!: Query
  @ByRole('status') private accessor status!: Query
  @ByRole('button') private accessor buttons!: Query

  /** Types the find text. */
  async find(text: string): Promise<void> {
    await this.input.fill(text)
  }

  /** The find text. */
  async query(): Promise<string> {
    return this.input.inputValue()
  }

  /** The match count, for example "2 of 25". It is empty with no find text. */
  async matchCount(): Promise<string> {
    return this.status.text()
  }

  /** Clicks the next button. */
  async next(): Promise<void> {
    await this.buttons.nth(1).click()
  }

  /** Clicks the previous button. */
  async previous(): Promise<void> {
    await this.buttons.nth(0).click()
  }

  /**
   * Presses Enter in the input: the next match. With `shift`, the previous match. It sends
   * the key events in the page (in-page only).
   */
  async pressEnter(shift = false): Promise<void> {
    await this.input.focus()
    const input = focused()
    if (input) sendKey(input, 'Enter', { shiftKey: shift })
    await this.self.waitFor('visible')
  }

  /** The accessible names of the previous and next buttons, in order. */
  async buttonNames(): Promise<string[]> {
    return this.buttons.map(async button => (await button.attribute('aria-label')) ?? '')
  }

  /** True when the find input has the focus (in-page only). */
  async isInputFocused(): Promise<boolean> {
    const bar = elementWithRole(this._scope, 'search')
    const active = focused()
    return active !== null && bar.contains(active) && active.tagName === 'INPUT'
  }
}
