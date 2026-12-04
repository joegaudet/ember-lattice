// Scroll at the edge during a drag (ADR 0029): the scroll step of one frame on each axis.
import { describe, expect, test } from 'vitest'
import { DEFAULT_EDGE_ZONE, edgeScrollDelta } from '../src/edge-scroll'

// A scroller at (100, 50), 400 wide and 300 high.
const box = { left: 100, top: 50, right: 500, bottom: 350 }
const none = { top: 0, bottom: 0, start: 0, end: 0 }
const zone = { size: 40, maxStep: 20 }

describe('edgeScrollDelta', () => {
  test('gives no step in the middle of the box', () => {
    expect(edgeScrollDelta({ x: 300, y: 200 }, box, none, zone)).toEqual({ block: 0, inline: 0 })
  })

  test('scrolls down near the bottom edge, and faster past it, up to the maximum', () => {
    const near = edgeScrollDelta({ x: 300, y: 340 }, box, none, zone).block
    const edge = edgeScrollDelta({ x: 300, y: 350 }, box, none, zone).block
    const past = edgeScrollDelta({ x: 300, y: 380 }, box, none, zone).block
    const far = edgeScrollDelta({ x: 300, y: 2000 }, box, none, zone).block
    expect(near).toBeGreaterThan(0)
    expect(edge).toBeGreaterThan(near)
    expect(past).toBeGreaterThan(edge)
    expect(far).toBe(zone.maxStep)
  })

  test('scrolls up near the top edge', () => {
    expect(edgeScrollDelta({ x: 300, y: 55 }, box, none, zone).block).toBeLessThan(0)
    expect(edgeScrollDelta({ x: 300, y: -500 }, box, none, zone).block).toBe(-zone.maxStep)
  })

  test('starts at the inner edge of the insets: the header and the pinned areas', () => {
    const insets = { top: 32, bottom: 30, start: 80, end: 60 }
    // Under the header (top 50 + 32 = 82), in the zone of 40 px.
    expect(edgeScrollDelta({ x: 300, y: 100 }, box, insets, zone).block).toBeLessThan(0)
    expect(edgeScrollDelta({ x: 300, y: 100 }, box, none, zone).block).toBe(0)
    // Over the pinned bottom rows (350 - 30 = 320).
    expect(edgeScrollDelta({ x: 300, y: 300 }, box, insets, zone).block).toBeGreaterThan(0)
    // Over the pinned start columns (100 + 80 = 180), in LTR the left side.
    expect(edgeScrollDelta({ x: 200, y: 200 }, box, insets, zone).inline).toBeLessThan(0)
    // Over the pinned end columns (500 - 60 = 440), in LTR the right side.
    expect(edgeScrollDelta({ x: 420, y: 200 }, box, insets, zone).inline).toBeGreaterThan(0)
  })

  test('the inline axis is logical: in RTL the left edge is the inline end', () => {
    const insets = { top: 0, bottom: 0, start: 80, end: 0 }
    const left = { x: 105, y: 200 }
    const right = { x: 495, y: 200 }
    expect(edgeScrollDelta(left, box, none, zone, 'ltr').inline).toBeLessThan(0)
    expect(edgeScrollDelta(left, box, none, zone, 'rtl').inline).toBeGreaterThan(0)
    expect(edgeScrollDelta(right, box, none, zone, 'rtl').inline).toBeLessThan(0)
    // In RTL the pinned start columns are on the right.
    expect(edgeScrollDelta({ x: 430, y: 200 }, box, insets, zone, 'rtl').inline).toBeLessThan(0)
    expect(edgeScrollDelta({ x: 430, y: 200 }, box, insets, zone, 'ltr').inline).toBe(0)
  })

  test('scrolls on the two axes at a corner', () => {
    const step = edgeScrollDelta({ x: 600, y: 400 }, box, none, zone)
    expect(step.block).toBeGreaterThan(0)
    expect(step.inline).toBeGreaterThan(0)
  })

  test('has a default zone', () => {
    expect(DEFAULT_EDGE_ZONE.size).toBeGreaterThan(0)
    expect(edgeScrollDelta({ x: 300, y: 349 }, box, none).block).toBeGreaterThan(0)
  })
})
