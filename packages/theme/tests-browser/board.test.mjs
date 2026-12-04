// The board styles (docs/prd/2026-12-01-m3-list-board-contract/index.html sections 2 and 6) on fixtures/board.html.
import { describe, test } from 'node:test'
import assert from 'node:assert/strict'
import { join } from 'node:path'
import { assertContrast, open, out, rect, style, transparent } from './page.mjs'

const near = (a, b, what) => assert.ok(Math.abs(a - b) < 1, `${what}: ${a} vs ${b}`)

describe('layout', () => {
  for (const dir of ['ltr', 'rtl']) {
    test(`lanes sit side by side from the inline start, with one fixed width (${dir})`, async () => {
      const page = await open('board', `dir=${dir}`)
      const boxes = await page.evaluate(() =>
        [...document.querySelectorAll('.lt-board-lane')].map(l =>
          l.getBoundingClientRect().toJSON(),
        ),
      )
      const board = await rect(page, '.lt-board')
      assert.equal(boxes.length, 3)
      for (const box of boxes) near(box.width, boxes[0].width, 'width')
      for (const box of boxes) near(box.top, boxes[0].top, 'top')
      const width = await page.evaluate(() =>
        getComputedStyle(document.querySelector('.lt-board')).getPropertyValue(
          '--lt-board-lane-inline-size',
        ),
      )
      assert.ok(width.trim().length > 0, 'the lane width is a token')
      if (dir === 'ltr') {
        near(boxes[0].left, board.left, 'first lane')
        assert.ok(boxes[1].left > boxes[0].right, 'a gap between lanes')
      } else {
        near(boxes[0].right, board.right, 'first lane')
        assert.ok(boxes[1].right < boxes[0].left, 'a gap between lanes')
      }
      await page.close()
    })
  }

  test('each lane list has the --lt-board-list-block-size, so it virtualizes in any host', async () => {
    const page = await open('board')
    const r = await page.evaluate(() => {
      const lane = document.querySelector('.lt-board-lane[data-lane="todo"]')
      const scroller = lane.querySelector('.lt-list-scroller')
      const token = getComputedStyle(lane).getPropertyValue('--lt-board-list-block-size').trim()
      return {
        token,
        root: lane.querySelector('.lt-list-root').getBoundingClientRect().height,
        scroll: [scroller.clientHeight, scroller.scrollHeight],
      }
    })
    assert.ok(r.token.length > 0)
    assert.ok(r.root > 200 && r.root < 600, `height ${r.root}`)
    assert.ok(r.scroll[1] > r.scroll[0], 'the lane scrolls')
    await page.close()
  })

  test('the board token reaches the lists in the lanes', async () => {
    const page = await open('board')
    const bg = await page.evaluate(() => {
      document.querySelector('.lt-board').style.setProperty('--lt-bg', 'rgb(1, 2, 3)')
      return getComputedStyle(document.querySelector('.lt-board .lt-list-root')).backgroundColor
    })
    assert.equal(bg, 'rgb(1, 2, 3)')
    await page.close()
  })

  test('the lane title shows the label and a count badge on one line', async () => {
    const page = await open('board')
    const title = await rect(page, '.lt-board-lane-title')
    const count = await rect(page, '.lt-board-lane-count')
    assert.ok(count.top >= title.top && count.bottom <= title.bottom)
    const s = await style(page, '.lt-board-lane-count')
    assert.equal(s['font-variant-numeric'], 'tabular-nums')
    const t = await style(page, '.lt-board-lane-title')
    assert.equal(t['margin-top'], '0px')
    await page.close()
  })

  test('a card does not select its text, and shows a grab cursor', async () => {
    const page = await open('board')
    const s = await style(page, '.lt-board-card')
    assert.equal(s['user-select'], 'none')
    assert.equal(s.cursor, 'grab')
    await page.close()
  })
})

describe('drag and drop', () => {
  test('the drop line spans the lane, 2px high, at its inline inset', async () => {
    const page = await open('board')
    const lane = await rect(page, '.lt-board-lane[data-lane="doing"]')
    const line = await rect(page, '.lt-board-drop-line')
    assert.equal(line.height, 2)
    assert.ok(line.left >= lane.left && line.right <= lane.right)
    assert.ok(line.width > lane.width - 16)
    // The inset starts at the padding box of the lane, inside its border.
    const border = await page.evaluate(
      () => document.querySelector('[data-lane="doing"]').clientTop,
    )
    near(line.top, lane.top + border + 120 - 1, 'top')
    const s = await style(page, '.lt-board-drop-line')
    assert.ok(!transparent(s['background-color']))
    assert.equal(s['pointer-events'], 'none')
    await page.close()
  })

  test('the drag preview is opaque, with a shadow, over the lanes', async () => {
    const page = await open('board')
    const s = await style(page, '.lt-board-drag-preview')
    assert.ok(!transparent(s['background-color']))
    assert.notEqual(s['box-shadow'], 'none')
    assert.ok(Number(s['z-index']) > 0)
    await page.close()
  })

  test('the picked-up card shows a dashed ring, not the focus ring', async () => {
    const page = await open('board')
    const s = await page.evaluate(() => {
      const el = document.querySelector('[data-picked-up]')
      const c = getComputedStyle(el)
      return { focused: el.matches(':focus-visible'), style: c.outlineStyle, width: c.outlineWidth }
    })
    assert.ok(s.focused, 'the fixture focuses the card')
    assert.equal(s.style, 'dashed')
    assert.ok(parseFloat(s.width) >= 2)
    await page.close()
  })

  test('forced colors keeps the drop line, the picked-up card and the preview visible', async () => {
    const page = await open('board', '', { forcedColors: 'active' })
    const line = await style(page, '.lt-board-drop-line')
    assert.equal(line['forced-color-adjust'], 'none')
    assert.ok(!transparent(line['background-color']))
    const picked = await style(page, '[data-picked-up]')
    assert.equal(picked['outline-style'], 'dashed')
    const preview = await style(page, '.lt-board-drag-preview')
    assert.equal(preview['outline-style'], 'solid')
    await page.screenshot({ path: join(out, 'board-forced-colors.png') })
    await page.close()
  })
})

describe('contrast (axe color-contrast)', () => {
  for (const mode of ['light', 'dark']) {
    for (const dir of ['ltr', 'rtl']) {
      test(`${mode} ${dir}: no contrast violations`, async t => {
        const page = await open('board', [mode === 'dark' ? 'dark' : '', `dir=${dir}`].join('&'))
        await page.screenshot({ path: join(out, `board-${mode}-${dir}.png`) })
        await assertContrast(t, page, 12)
        await page.close()
      })
    }
  }
})
