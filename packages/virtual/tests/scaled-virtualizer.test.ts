// @vitest-environment jsdom
import { describe, expect, it } from 'vitest'
import { Virtualizer, elementScroll, observeElementOffset } from '../src/core/index'
import { SAFE_MAX, ScaledScroll, bindScaledInput, toVirtualOffset } from '../src/scaled-scroll'

// ADR 0003: the `scrollScale` option sends the virtualizer's element reads and writes through
// a `ScaledScroll`. The element works in real px (a sizer of SAFE_MAX), the virtualizer in
// virtual px (the full list).
const ROW = 32
const VIEWPORT = 600

// A scroll element with layout: `scrollTop` keeps whole px and clamps to the sizer, as a browser
// does. A write fires `scroll` at once.
function scrollElement(sizer: number) {
  const el = document.createElement('div')
  let top = 0
  Object.defineProperties(el, {
    clientHeight: { value: VIEWPORT },
    clientWidth: { value: 400 },
    scrollHeight: { get: () => sizer },
    scrollWidth: { value: 400 },
    scrollTop: {
      get: () => top,
      set: (value: number) => {
        top = Math.round(Math.min(Math.max(value, 0), sizer - VIEWPORT))
        el.dispatchEvent(new Event('scroll'))
      },
    },
  })
  el.scrollTo = ((options: ScrollToOptions) => {
    el.scrollTop = options.top ?? top
  }) as typeof el.scrollTo
  return el
}

function setup(count: number) {
  const totalSize = count * ROW
  const scale = new ScaledScroll({ totalSize, viewportSize: VIEWPORT })
  const el = scrollElement(scale.sizerSize)
  const v = new Virtualizer<HTMLDivElement, Element>({
    count,
    estimateSize: () => ROW,
    overscan: 0,
    getScrollElement: () => el,
    scrollToFn: elementScroll,
    observeElementRect: (_instance, cb) => {
      cb({ width: 400, height: VIEWPORT })
    },
    observeElementOffset,
    scrollScale: scale,
  })
  v._didMount()
  v._willUpdate()
  return { v, el, scale, totalSize }
}

describe('Virtualizer with scrollScale', () => {
  it('scrolls to the last row above SAFE_MAX (100M px)', () => {
    const count = 3_125_000
    const { v, el, totalSize } = setup(count)
    expect(totalSize).toBe(100_000_000)

    v.scrollToIndex(count - 1, { align: 'end' })

    expect(el.scrollTop).toBe(SAFE_MAX - VIEWPORT)
    expect(v.scrollOffset).toBe(totalSize - VIEWPORT)
    expect(v.getVirtualItems().at(-1)?.index).toBe(count - 1)
  })

  it('keeps the exact virtual offset of its own write', () => {
    const { v, el, scale } = setup(3_125_000)

    v.scrollToOffset(50_000_001)

    expect(v.scrollOffset).toBe(50_000_001)
    expect(el.scrollTop).toBe(Math.round(scale.realOffset))
    expect(v.getVirtualItems()[0]?.index).toBe(Math.floor(50_000_001 / ROW))
  })

  it('maps a scroll that it did not write (a scrollbar drag) to a virtual offset', () => {
    const { v, el, scale } = setup(3_125_000)

    el.scrollTop = 5_000_000

    expect(v.scrollOffset).toBe(toVirtualOffset(5_000_000, scale.size))
  })

  it('moves one wheel step in virtual px with bindScaledInput', () => {
    const { v, el, scale } = setup(3_125_000)
    const unbind = bindScaledInput(el, scale)
    v.scrollToOffset(40_000_000)

    el.dispatchEvent(new WheelEvent('wheel', { deltaY: 100, cancelable: true }))

    expect(v.scrollOffset).toBe(40_000_100)
    unbind()
  })

  it('is the identity below SAFE_MAX', () => {
    const { v, el } = setup(1000)

    v.scrollToIndex(999, { align: 'end' })

    expect(el.scrollTop).toBe(1000 * ROW - VIEWPORT)
    expect(v.scrollOffset).toBe(1000 * ROW - VIEWPORT)
  })
})
