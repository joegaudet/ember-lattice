// The find bar: a search landmark with the find input, the match count, and previous and next.
// Enter goes to the next match, Shift+Enter to the previous one. A tooltip on each button shows
// its key.
import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { ChevronDown, ChevronUp } from 'lucide'
import Button from '@ember-joinery/ember/components/button'
import Icon from '@ember-joinery/ember/components/icon'
import { asInput } from '@ember-joinery/ember/components/input'
import Kbd from '@ember-joinery/ember/components/kbd'
import Tooltip from '@ember-joinery/ember/components/tooltip'
import { localeOf } from '../locale.ts'
import type { LocaleArgs } from '../locale.ts'
import type { FindMatch, FindModel } from './find-model.ts'

export interface FindBarSignature {
  Element: HTMLDivElement
  Args: LocaleArgs & {
    model: FindModel
    /** Called when the current match changes, so the app can scroll the grid to it. */
    onCurrentChange?: (match: FindMatch | undefined) => void
    /** The grid handle (`LatticeGrid.stateHost()`): the grid scrolls to the current match. */
    grid?: { scrollToCell(rowId: string, columnId: string): boolean }
  }
}

export class FindBar extends Component<FindBarSignature> {
  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

  get status() {
    const m = this.args.model
    return m.query ? this.l.t('ui.find.count', { position: m.position, count: m.count }) : ''
  }

  private changed() {
    const current = this.args.model.current
    if (current) this.args.grid?.scrollToCell(current.rowId, current.columnId)
    this.args.onCurrentChange?.(current)
  }

  onInput = (event: Event) => {
    this.args.model.query = (event.target as HTMLInputElement).value
    this.changed()
  }

  onKeyDown = (event: KeyboardEvent) => {
    if (event.key !== 'Enter') return
    event.preventDefault()
    if (event.shiftKey) this.previous()
    else this.next()
  }

  next = () => {
    this.args.model.next()
    this.changed()
  }

  previous = () => {
    this.args.model.previous()
    this.changed()
  }

  <template>
    <div class='lt-find' role='search' aria-label={{this.l.t 'ui.find.label'}} ...attributes>
      <input
        type='search'
        aria-label={{this.l.t 'ui.find.input'}}
        value={{@model.query}}
        {{asInput}}
        {{on 'input' this.onInput}}
        {{on 'keydown' this.onKeyDown}}
      />
      <span class='lt-find-count' role='status'>{{this.status}}</span>
      <Tooltip as |t|>
        <Button
          @variant='ghost'
          @size='icon-sm'
          type='button'
          aria-label={{this.l.t 'ui.find.previous'}}
          {{t.trigger}}
          {{on 'click' this.previous}}
        ><Icon @icon={{ChevronUp}} /></Button>
        <t.Content>{{this.l.t 'ui.find.previous'}} <Kbd>Shift+Enter</Kbd></t.Content>
      </Tooltip>
      <Tooltip as |t|>
        <Button
          @variant='ghost'
          @size='icon-sm'
          type='button'
          aria-label={{this.l.t 'ui.find.next'}}
          {{t.trigger}}
          {{on 'click' this.next}}
        ><Icon @icon={{ChevronDown}} /></Button>
        <t.Content>{{this.l.t 'ui.find.next'}} <Kbd>Enter</Kbd></t.Content>
      </Tooltip>
    </div>
  </template>
}
