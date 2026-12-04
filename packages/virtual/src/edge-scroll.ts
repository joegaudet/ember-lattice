// Scroll at the edge during a drag (ADR 0029). A pure function: the scroll step of one frame on
// each axis, from the pointer and the box of the scroller. The drag helper of the grid calls it
// in each animation frame. It does not use a Switchyard machine: scroll never goes through one.

export interface EdgePoint {
  x: number
  y: number
}

/** A box in client coordinates (a `DOMRect` fits). */
export interface EdgeBox {
  left: number
  top: number
  right: number
  bottom: number
}

/**
 * The parts at the edges of the scroller that do not move: the header and the pinned top rows
 * (`top`), the footer and the pinned bottom rows (`bottom`), and the pinned columns at the
 * inline start and the inline end. `start` and `end` are logical, so RTL is correct (ADR 0004).
 */
export interface EdgeInsets {
  top: number
  bottom: number
  start: number
  end: number
}

export interface EdgeZone {
  /** The depth of the zone inside each edge, in px, where the scroll starts. */
  size: number
  /** The largest step of one frame, in px. */
  maxStep: number
}

export const DEFAULT_EDGE_ZONE: EdgeZone = { size: 32, maxStep: 24 }

/** The step for a pointer `depth` px into the zone (or past the edge): 0 outside the zone. */
function stepFor(depth: number, zone: EdgeZone): number {
  if (depth <= 0) return 0
  // The step grows with the depth: the full zone and the same distance past the edge give the
  // largest step.
  return Math.min(zone.maxStep, Math.max(1, Math.ceil((zone.maxStep * depth) / (2 * zone.size))))
}

/**
 * The scroll step of one frame. `block` is positive down. `inline` is logical: positive to the
 * inline end, so in RTL a pointer at the left edge gives a positive step.
 */
export function edgeScrollDelta(
  pointer: EdgePoint,
  box: EdgeBox,
  insets: EdgeInsets,
  zone: EdgeZone = DEFAULT_EDGE_ZONE,
  dir: 'ltr' | 'rtl' = 'ltr',
): { block: number; inline: number } {
  const rtl = dir === 'rtl'
  const top = box.top + insets.top
  const bottom = box.bottom - insets.bottom
  const left = box.left + (rtl ? insets.end : insets.start)
  const right = box.right - (rtl ? insets.start : insets.end)
  const up = stepFor(top + zone.size - pointer.y, zone)
  const down = stepFor(pointer.y - (bottom - zone.size), zone)
  const toLeft = stepFor(left + zone.size - pointer.x, zone)
  const toRight = stepFor(pointer.x - (right - zone.size), zone)
  const physical = toRight - toLeft
  return { block: down - up, inline: rtl && physical !== 0 ? -physical : physical }
}
