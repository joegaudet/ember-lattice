// The cell of a `LatticeSheet`: the formatted value, the cell style, conditional formats, the
// invalid marker, and the marks of other users (ADR 0017). A merge is a grid span; the grid draws notes.
import Component from '@glimmer/component'
import { cached, tracked } from '@glimmer/tracking'
import { guidFor } from '@ember/object/internals'
import { htmlSafe } from '@ember/template'
import is from '@sindresorhus/is'
import { modifier } from 'ember-modifier'
import type { CellStyle } from '@ember-lattice/formula'
import type { LatticeCellSignature } from '@ember-lattice/ember'
import type { ConditionalResult, InputResult } from '../types.ts'
import { SheetRowRef } from './refs.ts'

/** A promise result as tracked state: `value` is undefined until the promise ends. */
class Later<T> {
  @tracked value: T | undefined
  constructor(promise: Promise<T>) {
    promise.then(
      v => (this.value = v),
      () => {},
    )
  }
}

/**
 * Only plain color values go into the style attribute: a hex color, a color name, or a theme
 * token `var(--name)` with an optional hex or name fallback.
 */
const COLOR = /^(#[0-9a-f]{3,8}|[a-z]+|var\(--[a-z0-9-]+(,\s*(#[0-9a-f]{3,8}|[a-z]+))?\))$/i
const safeColor = (value: string | undefined) => (value && COLOR.test(value) ? value : undefined)

/** Black or white, whichever has more contrast on the color. */
function textOn(color: string): string {
  const hex = /^#([0-9a-f]{6})$/i.exec(color)?.[1]
  if (!hex) return '#fff'
  const lin = (i: number) => {
    const c = parseInt(hex.slice(i, i + 2), 16) / 255
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4
  }
  const l = 0.2126 * lin(0) + 0.7152 * lin(2) + 0.0722 * lin(4)
  return (l + 0.05) / 0.05 > 1.05 / (l + 0.05) ? '#000' : '#fff'
}

function css(style: CellStyle | undefined): string[] {
  if (!style) return []
  const out: string[] = []
  if (style.bold) out.push('font-weight: 700')
  if (style.italic) out.push('font-style: italic')
  const lines = [style.underline && 'underline', style.strike && 'line-through'].filter(Boolean)
  if (lines.length) out.push(`text-decoration: ${lines.join(' ')}`)
  const color = safeColor(style.color)
  if (color) out.push(`color: ${color}`)
  const fill = safeColor(style.fill)
  if (fill) out.push(`background-color: ${fill}`)
  if (style.align) out.push(`text-align: ${style.align}`)
  if (style.wrap) out.push('white-space: normal')
  return out
}

/**
 * Puts the cell state on the gridcell: `aria-invalid`, and the ID of the description in its
 * `aria-describedby`. shortcut: the grid also writes `aria-describedby` (an open note or tooltip)
 * and then replaces this ID until the next change of the cell; give the grid a cell description
 * hook when that matters.
 */
const cellState = modifier(
  (element: Element, [invalid, descriptionId]: [boolean, string | undefined]) => {
    const cell = element.closest('[role="gridcell"]')
    if (!cell) return
    const ids = () => (cell.getAttribute('aria-describedby') ?? '').split(/\s+/).filter(Boolean)
    const setIds = (list: string[]) =>
      list.length
        ? cell.setAttribute('aria-describedby', list.join(' '))
        : cell.removeAttribute('aria-describedby')
    if (invalid) cell.setAttribute('aria-invalid', 'true')
    if (descriptionId && !ids().includes(descriptionId)) setIds([...ids(), descriptionId])
    return () => {
      if (invalid) cell.removeAttribute('aria-invalid')
      if (descriptionId) setIds(ids().filter(id => id !== descriptionId))
    }
  },
)

export default class SheetCell extends Component<LatticeCellSignature> {
  readonly descriptionId = `${guidFor(this)}-description`

  get ref(): SheetRowRef | undefined {
    const ref = this.args.row.original
    return ref instanceof SheetRowRef ? ref : undefined
  }

  get surface() {
    return this.ref?.surface
  }

  get book() {
    return this.surface?.workbook
  }

  get row() {
    return this.args.row.id
  }

  get col() {
    return this.args.column.id
  }

  get data() {
    return this.surface?.sheet.cell(this.row, this.col)
  }

  get text() {
    const s = this.surface
    return s ? s.workbook.display(s.sheetId, this.row, this.col).text : ''
  }

  @cached get conditional(): Later<ConditionalResult> | undefined {
    const s = this.surface
    if (!s || !s.sheet.rules.some(r => s.contains(r.range, this.row, this.col))) return undefined
    // The read makes the cache depend on the value.
    void this.data?.computed
    return new Later(s.workbook.conditionalFormat(s.sheetId, this.row, this.col))
  }

  @cached get validity(): Later<InputResult> | undefined {
    const s = this.surface
    const value = this.data?.computed ?? this.data?.value
    if (!s || is.nullOrUndefined(value)) return undefined
    if (!s.sheet.validations.some(v => s.contains(v.range, this.row, this.col))) return undefined
    return new Later(s.workbook.validate(s.sheetId, this.row, this.col, value, s.locale()))
  }

  get invalid() {
    return this.validity?.value?.ok === false
  }

  /** The text that a screen reader gets for the cell: the validation note and the peer marks. */
  get description(): string {
    const parts: string[] = []
    const result = this.validity?.value
    if (result && !result.ok) parts.push(result.message)
    const peers = this.peers
    const l = this.surface?.locale()
    if (l && peers) {
      if (peers.lock) parts.push(l.t('sheet.peerLock', { name: peers.lock.name }))
      else if (peers.cursor) parts.push(l.t('sheet.peerCursor', { name: peers.cursor.name }))
      else if (peers.selection) {
        parts.push(l.t('sheet.peerSelection', { name: peers.selection.name }))
      }
    }
    return parts.join(' ')
  }

  get describedBy() {
    return this.description ? this.descriptionId : undefined
  }

  get peers() {
    return this.surface?.peersAt(this.row, this.col)
  }

  get peerLabelStyle() {
    const color = safeColor(this.peers?.cursor?.color)
    return color ? htmlSafe(`background-color: ${color}; color: ${textOn(color)}`) : undefined
  }

  get style() {
    const data = this.data
    const book = this.book
    const rules: string[] = []
    if (is.number(data?.computed)) rules.push('text-align: end')
    rules.push(...css(data?.style ? book?.styles.get(data.style) : undefined))
    const s = this.surface
    const formatted = s ? s.workbook.display(s.sheetId, this.row, this.col).color : undefined
    const formatColor = safeColor(formatted)
    if (formatColor) rules.push(`color: ${formatColor}`)
    const cf = this.conditional?.value
    if (cf) {
      rules.push(...css(cf.style))
      const fill = safeColor(cf.fill)
      if (fill) rules.push(`background-color: ${fill}`)
      const bar = cf.bar && safeColor(cf.bar.color)
      if (cf.bar && bar) {
        const pct = Math.round(cf.bar.length * 100)
        rules.push(
          `background-image: linear-gradient(to right, ${bar} ${pct}%, transparent ${pct}%)`,
        )
      }
    }
    const peers = this.peers
    const ring = safeColor(peers?.cursor?.color ?? peers?.selection?.color)
    if (ring) rules.push(`--lt-sheet-peer: ${ring}`)
    return htmlSafe(rules.join('; '))
  }

  get hasConditional() {
    const cf = this.conditional?.value
    return !!cf && (!!cf.style || !!cf.fill || !!cf.bar)
  }

  <template>
    <span
      class='lt-sheet-cell'
      style={{this.style}}
      data-cf={{if this.hasConditional 'true'}}
      data-invalid={{if this.invalid 'true'}}
      data-peer-cursor={{if this.peers.cursor 'true'}}
      data-peer-selection={{if this.peers.selection 'true'}}
      data-locked={{if this.peers.lock 'true'}}
      {{cellState this.invalid this.describedBy}}
    >
      {{this.text}}
      {{#if this.description}}
        <span id={{this.descriptionId}} hidden aria-hidden='true'>{{this.description}}</span>
      {{/if}}
      {{#if this.peers.cursor}}
        <span class='lt-sheet-peer-label' aria-hidden='true' style={{this.peerLabelStyle}}>
          {{this.peers.cursor.name}}
        </span>
      {{/if}}
    </span>
  </template>
}
