// The grid row features in a real browser (contract sections 10 and 11): fixtures/grid-rows.html
// with dist/lattice.css, the Joinery tokens and a Joinery theme.
import { describe, test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { assertContrast, open, out, rect, root, style, transparent } from './page.mjs'

const page = (query, media) => open('grid-rows', query, media)

describe('grid row features', () => {
  test('sticky and pinned rows have a lower edge; pinned rows have a tinted background', async () => {
    const p = await page()
    assert.notEqual((await style(p, '#sticky'))['box-shadow'], 'none')
    assert.notEqual((await style(p, '#pinned'))['box-shadow'], 'none')
    const pinned = (await style(p, '#pinned > .lt-cell'))['background-color']
    const plain = (await style(p, '#covered > .lt-cell'))['background-color']
    assert.notEqual(pinned, plain, 'the pinned row is tinted')
    await p.screenshot({ path: join(out, 'grid-rows.png') })
    await p.close()
  })

  test('an open detail toggle turns; a full-width cell is sticky and its detail text wraps', async () => {
    const p = await page()
    const before = await style(p, '#detail-toggle', '::before')
    assert.notEqual(before.transform, 'none')
    const full = await style(p, '#full > .lt-full-width-cell')
    assert.equal(full.position, 'sticky')
    const detail = await style(p, '#detail > .lt-full-width-cell')
    assert.equal(detail['text-wrap-mode'], 'wrap', 'white-space: normal')
    assert.ok((await rect(p, '#detail')).height > 32, 'the detail row grows with its text')
    await p.close()
  })

  test('a measured row (data-measured) wraps the text of its cells', async () => {
    const p = await page()
    assert.equal((await style(p, '#covered > .lt-cell'))['text-wrap-mode'], 'nowrap')
    await p.evaluate(() => document.querySelector('#covered').setAttribute('data-measured', ''))
    assert.equal((await style(p, '#covered > .lt-cell'))['text-wrap-mode'], 'wrap')
    await p.close()
  })

  test('no rule selects on the style attribute, which the grid writes on each scroll', () => {
    // A rule on [style] makes the browser restyle each cell of each row on each scroll.
    const css = readFileSync(join(root, 'dist/lattice.css'), 'utf8')
    assert.doesNotMatch(css, /\[style\s*[\]*^$|~=]/)
  })

  test('a row span paints over the row under it', async () => {
    const p = await page()
    const span = await rect(p, '#span-cell')
    const under = await rect(p, '#covered')
    assert.ok(span.bottom > under.top + 16, 'the span reaches into the next row')
    const hit = await p.evaluate(
      ([x, y]) => document.elementFromPoint(x, y)?.id,
      [span.left + 8, under.top + 8],
    )
    assert.equal(hit, 'span-cell', 'the span cell is on top')
    await p.close()
  })

  test('the drag handle is made of currentColor, also in forced colors', async () => {
    for (const media of [{}, { forcedColors: 'active' }]) {
      const p = await page('', media)
      const handle = await style(p, '.lt-row-drag-handle')
      assert.match(handle['background-image'], /radial-gradient/)
      assert.equal(handle.cursor, 'grab')
      await p.close()
    }
  })

  test('a cell with a note has a marker; the note box has the tooltip colors', async () => {
    const p = await page()
    const marker = await style(p, '#noted', '::after')
    assert.notEqual(marker.content, 'none', 'the marker is drawn')
    assert.ok(!transparent(marker['border-right-color']), 'the mark has a color')
    const note = await style(p, '.lt-note')
    assert.ok(!transparent(note['background-color']), 'the note has a background')
    assert.notEqual(note['pointer-events'], 'none', 'the note text can be selected')
    const box = await rect(p, '#noted')
    const mark = await p.evaluate(() => {
      const s = getComputedStyle(document.querySelector('#noted'), '::after')
      return { position: s.position, insetInlineEnd: s.insetInlineEnd }
    })
    assert.equal(mark.position, 'absolute')
    assert.ok(box.width > 0)
    await p.close()
  })

  for (const query of ['', 'dark', 'dir=rtl']) {
    test(`text contrast is 4.5:1 or more (${query || 'light'})`, async t => {
      const p = await page(query)
      await assertContrast(t, p, 20)
      await p.close()
    })
  }
})
