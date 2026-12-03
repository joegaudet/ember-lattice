// The quick filter: one search input over all columns. It writes the global filter after a
// debounce, and keeps the advanced filter. A test waiter holds the debounce, so `settled()`
// waits for the write.
import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { registerDestructor } from '@ember/destroyable'
import type Owner from '@ember/owner'
import { buildWaiter } from '@ember/test-waiters'
import { asInput } from '@ember-joinery/ember/components/input'
import { quickFilterText, setQuickFilter } from './filter/filter-fns.ts'
import { localeOf } from './locale.ts'
import type { LocaleArgs } from './locale.ts'
import type { UiTable } from './types.ts'

const waiter = buildWaiter('@ember-lattice/ui:quick-filter')

export interface QuickFilterSignature {
  Element: HTMLInputElement
  Args: LocaleArgs & {
    table: UiTable
    /** The wait in ms after the last key. Default: 300. */
    debounce?: number
    /** The accessible name. Default: the `ui.quickFilter.label` locale text. */
    label?: string
  }
}

export class QuickFilter extends Component<QuickFilterSignature> {
  private timer: ReturnType<typeof setTimeout> | undefined
  private token: unknown

  constructor(owner: Owner, args: QuickFilterSignature['Args']) {
    super(owner, args)
    registerDestructor(this, () => this.stop())
  }

  /** Stops the pending write, and ends its waiter. */
  private stop() {
    clearTimeout(this.timer)
    if (this.token) waiter.endAsync(this.token)
    this.token = undefined
  }

  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

  get text() {
    return quickFilterText(this.args.table)
  }

  private apply = (text: string) => setQuickFilter(this.args.table, text)

  onInput = (event: Event) => {
    const text = (event.target as HTMLInputElement).value
    this.stop()
    this.token = waiter.beginAsync()
    this.timer = setTimeout(() => {
      this.stop()
      this.apply(text)
    }, this.args.debounce ?? 300)
  }

  <template>
    <input
      class='lt-quick-filter'
      type='search'
      aria-label={{if @label @label (this.l.t 'ui.quickFilter.label')}}
      placeholder={{this.l.t 'ui.quickFilter.placeholder'}}
      value={{this.text}}
      {{asInput}}
      {{on 'input' this.onInput}}
      ...attributes
    />
  </template>
}
