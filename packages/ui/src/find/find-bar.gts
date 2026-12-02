// The find bar: a search landmark with the find input, the match count, and previous and next.
// Enter goes to the next match, Shift+Enter to the previous one.
import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import type { FindMatch, FindModel } from './find-model.ts'

export interface FindBarSignature {
  Element: HTMLDivElement
  Args: {
    model: FindModel
    /** Called when the current match changes, so the app can scroll the grid to it. */
    onCurrentChange?: (match: FindMatch | undefined) => void
    /** The grid handle (`LatticeGrid.stateHost()`): the grid scrolls to the current match. */
    grid?: { scrollToCell(rowId: string, columnId: string): boolean }
  }
}

export class FindBar extends Component<FindBarSignature> {
  get status() {
    const m = this.args.model
    return m.query ? `${m.position} of ${m.count}` : ''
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
    <div class='lt-find' role='search' aria-label='Find in grid' ...attributes>
      <input
        type='search'
        aria-label='Find'
        value={{@model.query}}
        {{on 'input' this.onInput}}
        {{on 'keydown' this.onKeyDown}}
      />
      <span class='lt-find-count' role='status'>{{this.status}}</span>
      <button type='button' aria-label='Previous match' {{on 'click' this.previous}}>↑</button>
      <button type='button' aria-label='Next match' {{on 'click' this.next}}>↓</button>
    </div>
  </template>
}
