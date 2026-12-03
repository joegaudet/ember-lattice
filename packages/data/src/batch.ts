import is from '@sindresorhus/is'

/** Call `callback` on the next animation frame, or on the next task where no frame exists. */
export const nextFrame = (callback: () => void) => {
  if (is.function(globalThis.requestAnimationFrame)) requestAnimationFrame(() => callback())
  else setTimeout(callback, 0)
}

/** Collects the items of one frame and applies them in one call (`applyTransactionAsync`). */
export class TransactionBatcher<T> {
  private queue: T[] = []
  private waiting: Array<() => void> = []

  private apply: (items: T[]) => void
  private schedule: (callback: () => void) => void

  constructor(apply: (items: T[]) => void, schedule: (callback: () => void) => void = nextFrame) {
    this.apply = apply
    this.schedule = schedule
  }

  /** Resolves when the frame applied the item. */
  add(item: T): Promise<void> {
    if (this.queue.length === 0) this.schedule(this.flush)
    this.queue.push(item)
    return new Promise(resolve => this.waiting.push(resolve))
  }

  flush = () => {
    const items = this.queue
    const waiting = this.waiting
    this.queue = []
    this.waiting = []
    if (items.length > 0) this.apply(items)
    for (const resolve of waiting) resolve()
  }
}
