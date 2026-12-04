// The editing styles (docs/prd/2026-12-01-m2-grid-contract/index.html section 8) on fixtures/editing.html: the range,
// the fill handle, dirty cells, find matches and the overlay editor.
import { describe, test } from 'node:test'
import assert from 'node:assert/strict'
import { join } from 'node:path'
import { assertContrast, open, out, rect, style, transparent } from './page.mjs'
import { composite, contrast } from './contrast.mjs'

const cell = (row, col) =>
  `.lt-body .lt-row[data-row-id="r${row}"] .lt-cell[aria-colindex="${col + 1}"]`
const near = (a, b, what) => assert.ok(Math.abs(a - b) < 1, `${what}: ${a} vs ${b}`)

describe('range', () => {
  for (const mode of ['light', 'dark']) {
    test(`a range cell has --lt-range-bg over the row, and text with 4.5:1 (${mode})`, async () => {
      const page = await open('editing', mode === 'dark' ? 'dark&noeditor' : 'noeditor')
      const inside = await style(page, cell(2, 2))
      const outside = await style(page, cell(2, 4))
      assert.match(inside['background-image'], /gradient/)
      assert.equal(outside['background-image'], 'none')
      const tint = await page.evaluate(() =>
        getComputedStyle(document.querySelector('.lt-grid')).getPropertyValue('--lt-range-bg'),
      )
      const shown = await composite(page, tint, inside['background-color'])
      assert.notEqual(shown, outside['background-color'])
      const ratio = await contrast(page, inside.color, shown)
      assert.ok(ratio >= 4.5, `ratio ${ratio.toFixed(2)}`)
      await page.close()
    })
  }

  test('a pinned range cell stays opaque', async () => {
    const page = await open('editing', 'noeditor')
    const pinned = await style(page, cell(2, 0))
    assert.match(pinned['background-image'], /gradient/)
    assert.ok(!transparent(pinned['background-color']), pinned['background-color'])
    assert.equal(pinned.position, 'sticky')
    await page.close()
  })

  for (const mode of ['light', 'dark']) {
    test(`the focus ring has 3:1 on the range cell (${mode})`, async () => {
      const page = await open('editing', mode === 'dark' ? 'dark&noeditor' : 'noeditor')
      await page.focus(cell(1, 1))
      const s = await style(page, cell(1, 1))
      const tint = await page.evaluate(() =>
        getComputedStyle(document.querySelector('.lt-grid')).getPropertyValue('--lt-range-bg'),
      )
      const shown = await composite(page, tint, s['background-color'])
      const ratio = await contrast(page, s['outline-color'], shown)
      assert.ok(ratio >= 3, `ratio ${ratio.toFixed(2)}`)
      await page.close()
    })
  }

  test('forced colors: a range cell uses Highlight, and its text HighlightText', async () => {
    const page = await open('editing', 'noeditor', { forcedColors: 'active' })
    const inside = await style(page, cell(2, 2))
    const outside = await style(page, cell(2, 4))
    assert.notEqual(inside['background-image'], outside['background-image'])
    assert.notEqual(inside.color, outside.color)
    await page.close()
  })
})

describe('fill handle', () => {
  for (const dir of ['ltr', 'rtl']) {
    test(`a small square in the block-end, inline-end corner of the cell (${dir})`, async () => {
      const page = await open('editing', `noeditor&dir=${dir}`)
      const host = await rect(page, cell(3, 2))
      const handle = await rect(page, '.lt-fill-handle')
      assert.ok(handle.width >= 6 && handle.width <= 10, `width ${handle.width}`)
      assert.equal(handle.width, handle.height)
      // The cell clips at its padding box, so the handle is inside the 1px cell border.
      const inside = (a, b, what) => assert.ok(Math.abs(a - b) <= 1, `${what}: ${a} vs ${b}`)
      inside(handle.bottom, host.bottom, 'bottom')
      if (dir === 'ltr') inside(handle.right, host.right, 'right')
      else inside(handle.left, host.left, 'left')
      const s = await style(page, '.lt-fill-handle')
      assert.equal(s.cursor, 'crosshair')
      assert.ok(!transparent(s['background-color']))
      await page.close()
    })
  }

  test('forced colors keeps the fill handle visible', async () => {
    const page = await open('editing', 'noeditor', { forcedColors: 'active' })
    const s = await style(page, '.lt-fill-handle')
    assert.equal(s['forced-color-adjust'], 'none')
    assert.ok(!transparent(s['background-color']))
    assert.notEqual(s['border-top-style'], 'none')
    await page.screenshot({ path: join(out, 'editing-forced-colors.png') })
    await page.close()
  })
})

describe('dirty cells', () => {
  test('a dirty cell shows a corner triangle (a shape, not color only)', async () => {
    const page = await open('editing', 'noeditor')
    const mark = await style(page, `${cell(5, 4)}`, '::before')
    assert.notEqual(mark.content, 'none')
    assert.equal(mark.position, 'absolute')
    assert.ok(parseFloat(mark['border-top-width']) >= 6, mark['border-top-width'])
    const clean = await style(page, `${cell(5, 3)}`, '::before')
    assert.equal(clean.content, 'none')
    await page.close()
  })

  test('the dirty mark sits on the inline-start corner, also in RTL', async () => {
    for (const dir of ['ltr', 'rtl']) {
      const page = await open('editing', `noeditor&dir=${dir}`)
      const r = await page.evaluate(
        sel => {
          const el = document.querySelector(sel)
          const box = el.getBoundingClientRect()
          const s = getComputedStyle(el, '::before')
          return { box: box.toJSON(), start: s.insetInlineStart, top: s.top }
        },
        cell(5, 4),
      )
      assert.equal(r.start, '0px', dir)
      assert.equal(r.top, '0px', dir)
      await page.close()
    }
  })

  test('a pinned dirty cell stays sticky', async () => {
    const page = await open('editing', 'noeditor')
    await page.evaluate(() =>
      document
        .querySelector('.lt-row[data-row-id="r0"] .lt-cell[data-pinned]')
        .setAttribute('data-dirty', ''),
    )
    const s = await style(page, '.lt-row[data-row-id="r0"] .lt-cell[data-pinned]')
    assert.equal(s.position, 'sticky')
    await page.close()
  })

  test('forced colors keeps the dirty mark', async () => {
    const page = await open('editing', 'noeditor', { forcedColors: 'active' })
    const mark = await style(page, `${cell(5, 4)}`, '::before')
    assert.notEqual(mark.content, 'none')
    assert.ok(!transparent(mark['border-top-color']), mark['border-top-color'])
    await page.close()
  })
})

describe('find matches', () => {
  test('a match has a background; the current match also has an outline (not color only)', async () => {
    const page = await open('editing', 'noeditor')
    const match = await style(page, '[data-find-match="match"]')
    const current = await style(page, '[data-find-match="current"]')
    const plain = await style(page, cell(7, 4))
    assert.notEqual(match['background-image'], plain['background-image'])
    assert.equal(current['outline-style'], 'solid')
    assert.ok(parseFloat(current['outline-width']) >= 2)
    await page.close()
  })

  test('forced colors keeps the matches visible', async () => {
    const page = await open('editing', 'noeditor', { forcedColors: 'active' })
    const match = await style(page, '[data-find-match="match"]')
    const current = await style(page, '[data-find-match="current"]')
    const plain = await style(page, cell(7, 4))
    assert.notEqual(match['background-image'], plain['background-image'])
    assert.equal(current['outline-style'], 'solid')
    await page.close()
  })
})

describe('editor', () => {
  for (const density of ['compact', 'normal', 'comfortable']) {
    test(`the editor covers the cell exactly, with no layout shift (${density})`, async () => {
      const page = await open('editing', `density=${density}`)
      const before = await page.evaluate(() => window.editedCell.getBoundingClientRect().toJSON())
      const editor = await rect(page, '.lt-editor')
      const input = await rect(page, '.lt-editor input')
      for (const side of ['left', 'top', 'width', 'height']) near(editor[side], before[side], side)
      near(input.height, before.height, 'input height')
      near(input.width, before.width, 'input width')
      const after = await page.evaluate(() => window.editedCell.getBoundingClientRect().toJSON())
      assert.deepEqual(after, before)
      await page.close()
    })
  }

  for (const mode of ['light', 'dark']) {
    test(`the focused editor shows a 2px ring with 3:1 (${mode})`, async () => {
      const page = await open('editing', mode === 'dark' ? 'dark' : '')
      await page.focus('.lt-editor input')
      const s = await style(page, '.lt-editor')
      assert.equal(s['outline-style'], 'solid')
      assert.ok(parseFloat(s['outline-width']) >= 2)
      assert.ok(!transparent(s['background-color']))
      const bg = await page.evaluate(() => getComputedStyle(document.body).backgroundColor)
      const ratio = await contrast(page, s['outline-color'], bg)
      assert.ok(ratio >= 3, `ratio ${ratio.toFixed(2)}`)
      await page.close()
    })
  }

  test('an error shows under the editor, in the editor width', async () => {
    const page = await open('editing', 'error')
    const editor = await rect(page, '.lt-editor')
    const input = await rect(page, '.lt-editor input')
    const error = await rect(page, '.lt-editor-error')
    assert.ok(error.top >= input.bottom - 1)
    near(error.width, editor.width, 'width')
    await page.close()
  })

  test('the overlay uses the dark color scheme in dark mode, for native controls', async () => {
    const page = await open('editing', 'dark')
    const s = await style(page, '.lt-editor input')
    assert.equal(s['color-scheme'], 'dark')
    await page.close()
  })

  test('forced colors keeps the editor ring', async () => {
    const page = await open('editing', '', { forcedColors: 'active' })
    await page.focus('.lt-editor input')
    const s = await style(page, '.lt-editor')
    assert.equal(s['outline-style'], 'solid')
    await page.close()
  })
})

describe('contrast (axe color-contrast)', () => {
  for (const mode of ['light', 'dark']) {
    for (const dir of ['ltr', 'rtl']) {
      test(`${mode} ${dir}: no contrast violations`, async t => {
        const page = await open(
          'editing',
          [mode === 'dark' ? 'dark' : '', `dir=${dir}`, 'error'].join('&'),
        )
        await page.focus('.lt-editor input')
        await page.screenshot({ path: join(out, `editing-${mode}-${dir}.png`) })
        await assertContrast(t, page, 20)
        await page.close()
      })
    }
  }
})
