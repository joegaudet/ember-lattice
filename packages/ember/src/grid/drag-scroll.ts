// The drag helper of the grid (ADR 0029): while a pointer drag is active, an animation frame
// loop scrolls the grid when the pointer is at an edge of the area that moves. It is not a
// Switchyard machine, because scroll never goes through a machine. The step comes from
// `edgeScrollDelta` of `@ember-lattice/virtual`, and the grid scrolls through its virtualizers,
// so scaled scroll (ADR 0003) and RTL (ADR 0004) stay correct.
import { DEFAULT_EDGE_ZONE, edgeScrollDelta } from '@ember-lattice/virtual'
import type { EdgeBox, EdgeInsets, EdgePoint, EdgeZone } from '@ember-lattice/virtual'

export interface DragScrollOptions {
  /** The box of the scroll area, without the scroll bars, in client coordinates. */
  box: () => EdgeBox
  /** The header, the footer and the pinned areas: the parts that do not move. */
  insets: () => EdgeInsets
  dir: () => 'ltr' | 'rtl'
  /** Scroll by a step: `block` down, `inline` to the inline end (logical). */
  scrollBy: (block: number, inline: number) => void
  /** The axes that scroll. A row drag scrolls the block axis, a column move the inline axis. */
  axes?: 'both' | 'block' | 'inline'
  /** Called after each frame that scrolled, with the last pointer. */
  onScroll?: (pointer: EdgePoint) => void
  zone?: EdgeZone
}

export interface DragScroll {
  /** The pointer moved. The first move starts the frame loop. */
  move(pointer: EdgePoint): void
  /** Ends the loop. */
  stop(): void
  /** True when the drag scrolled at least one time. */
  readonly scrolled: boolean
}

export function startDragScroll(options: DragScrollOptions): DragScroll {
  const axes = options.axes ?? 'both'
  let pointer: EdgePoint | null = null
  let frame: number | null = null
  let stopped = false
  let scrolled = false
  const tick = () => {
    frame = null
    if (stopped || !pointer) return
    const step = edgeScrollDelta(
      pointer,
      options.box(),
      options.insets(),
      options.zone ?? DEFAULT_EDGE_ZONE,
      options.dir(),
    )
    const block = axes === 'inline' ? 0 : step.block
    const inline = axes === 'block' ? 0 : step.inline
    if (block !== 0 || inline !== 0) {
      options.scrollBy(block, inline)
      scrolled = true
      options.onScroll?.(pointer)
    }
    frame = requestAnimationFrame(tick)
  }
  return {
    move(next) {
      pointer = next
      if (frame === null && !stopped) frame = requestAnimationFrame(tick)
    },
    stop() {
      stopped = true
      if (frame !== null) cancelAnimationFrame(frame)
      frame = null
    },
    get scrolled() {
      return scrolled
    },
  }
}

/**
 * A point outside the box moves to the nearest point 1 px inside the scroll area, on each axis
 * where it is outside. A point inside the box does not move, so it can hit a pinned cell.
 */
export function clampToArea(point: EdgePoint, box: EdgeBox, insets: EdgeInsets, rtl: boolean) {
  const top = box.top + insets.top
  const bottom = box.bottom - insets.bottom
  const left = box.left + (rtl ? insets.end : insets.start)
  const right = box.right - (rtl ? insets.start : insets.end)
  const inside = (v: number, min: number, max: number) => v >= min && v <= max
  return {
    x: inside(point.x, box.left, box.right)
      ? point.x
      : Math.min(Math.max(point.x, left + 1), right - 1),
    y: inside(point.y, top, bottom) ? point.y : Math.min(Math.max(point.y, top + 1), bottom - 1),
  }
}
