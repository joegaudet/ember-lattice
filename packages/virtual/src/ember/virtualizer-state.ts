import { consumeTag, createTag, dirtyTag } from '@glimmer/validator'
import {
  Virtualizer,
  elementScroll,
  observeElementOffset,
  observeElementRect,
} from '../core/index.ts'
import type { PartialKeys, VirtualItem, VirtualizerOptions } from '../core/index.ts'

/** The options of `VirtualizerState`. The scroll element comes from `attach`, not an option. */
export type VirtualizerStateOptions<TItemElement extends Element = Element> = PartialKeys<
  Omit<VirtualizerOptions<HTMLElement, TItemElement>, 'getScrollElement'>,
  'observeElementRect' | 'observeElementOffset' | 'scrollToFn'
>

/**
 * A `Virtualizer` for Glimmer. Each `onChange` of the virtualizer dirties a Glimmer tag, so a
 * template that reads `virtualItems` or `totalSize` renders again when the range changes.
 */
export class VirtualizerState<TItemElement extends Element = Element> {
  // One raw Glimmer tag, as the engine atoms use (ADR 0001): a read consumes it, a change dirties it.
  private _tag = createTag()
  readonly virtualizer: Virtualizer<HTMLElement, TItemElement>
  private _element: HTMLElement | null = null

  constructor(options: VirtualizerStateOptions<TItemElement>) {
    this.virtualizer = new Virtualizer(this._resolve(options))
  }

  get virtualItems(): Array<VirtualItem> {
    consumeTag(this._tag)
    return this.virtualizer.getVirtualItems()
  }

  get totalSize(): number {
    consumeTag(this._tag)
    return this.virtualizer.getTotalSize()
  }

  setOptions(options: VirtualizerStateOptions<TItemElement>): void {
    this.virtualizer.setOptions(this._resolve(options))
    this.virtualizer._willUpdate()
    dirtyTag(this._tag)
  }

  /** Attach the scroll element. The returned function detaches it. */
  attach(element: HTMLElement): () => void {
    this._element = element
    const cleanup = this.virtualizer._didMount()
    this.virtualizer._willUpdate()
    return () => {
      cleanup()
      this._element = null
      this.virtualizer._willUpdate()
      dirtyTag(this._tag)
    }
  }

  private _resolve(
    options: VirtualizerStateOptions<TItemElement>,
  ): VirtualizerOptions<HTMLElement, TItemElement> {
    return {
      observeElementRect,
      observeElementOffset,
      scrollToFn: elementScroll,
      // Glimmer renders in the microtask after a ResizeObserver callback, still in the same
      // ResizeObserver loop. A render there mounts and observes new items, and the browser
      // reports "ResizeObserver loop completed with undelivered notifications". So the
      // callback only schedules the sizes, and the next animation frame applies them.
      useAnimationFrameWithResizeObserver: true,
      ...options,
      getScrollElement: () => this._element,
      onChange: (instance, sync) => {
        dirtyTag(this._tag)
        options.onChange?.(instance, sync)
      },
    }
  }
}
