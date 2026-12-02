import Modifier from 'ember-modifier'
import { registerDestructor } from '@ember/destroyable'
import type Owner from '@ember/owner'
import type { ArgsFor } from 'ember-modifier'

/** A value that a scroll element attaches to, as `VirtualizerState`. */
export interface ScrollElementTarget {
  attach(element: HTMLElement): () => void
}

export interface VirtualScrollSignature {
  Element: HTMLElement
  Args: { Positional: [ScrollElementTarget] }
}

/**
 * `{{virtualScroll this.state}}` on the scroll element attaches it to a `VirtualizerState`.
 * When the modifier is destroyed, or gets a different state, it detaches the element.
 */
export default class VirtualScroll extends Modifier<VirtualScrollSignature> {
  private _target: ScrollElementTarget | null = null
  private _detach: (() => void) | null = null

  constructor(owner: Owner, args: ArgsFor<VirtualScrollSignature>) {
    super(owner, args)
    registerDestructor(this, () => this._detach?.())
  }

  modify(element: HTMLElement, [target]: [ScrollElementTarget]): void {
    if (target === this._target) return
    this._detach?.()
    this._target = target
    this._detach = target.attach(element)
  }
}
