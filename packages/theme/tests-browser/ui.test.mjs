// The @ember-lattice/ui and @ember-lattice/charts styles on fixtures/ui.html. The theme styles
// the Lattice layout and the native controls; Joinery styles its own components.
import { describe, test } from 'node:test'
import assert from 'node:assert/strict'
import { join } from 'node:path'
import { assertContrast, open, out, rect, style } from './page.mjs'
import { contrast } from './contrast.mjs'

const sameRow = (a, b) => a.top < b.bottom && b.top < a.bottom

describe('layout', () => {
  test('the toolbar puts the search and the density on one row', async () => {
    const page = await open('ui')
    const search = await rect(page, '.lt-quick-filter')
    const density = await rect(page, '.lt-density')
    assert.ok(sameRow(search, density))
    assert.equal((await style(page, '.lt-toolbar')).display, 'flex')
    await page.close()
  })

  test('the status bar puts its counts on one row, with numbers of equal width', async () => {
    const page = await open('ui')
    const items = await page.evaluate(() =>
      [...document.querySelectorAll('.lt-status')].map(s => s.getBoundingClientRect().toJSON()),
    )
    for (const item of items) assert.ok(sameRow(item, items[0]))
    assert.ok(items[1].left - items[0].right >= 8, 'a gap between the counts')
    assert.equal((await style(page, '.lt-status'))['font-variant-numeric'], 'tabular-nums')
    await page.close()
  })

  test('the find bar puts the field, the count and the buttons on one row', async () => {
    const page = await open('ui')
    const boxes = await page.evaluate(() =>
      [...document.querySelector('.lt-find').children].map(c => c.getBoundingClientRect().toJSON()),
    )
    for (const box of boxes) assert.ok(sameRow(box, boxes[0]))
    await page.close()
  })

  for (const dir of ['ltr', 'rtl']) {
    test(`the side bar tabs sit beside the panel, on the inline start (${dir})`, async () => {
      const page = await open('ui', `dir=${dir}`)
      const tabs = await rect(page, '.lt-side-bar-tabs')
      const panel = await rect(page, '.lt-side-bar-panel')
      assert.ok(sameRow(tabs, panel))
      if (dir === 'ltr') assert.ok(tabs.right <= panel.left)
      else assert.ok(tabs.left >= panel.right)
      const bar = await rect(page, '.lt-side-bar')
      assert.equal(bar.height, 320, 'the side bar fills its host')
      await page.close()
    })

    test(`the columns tree indents each level by --lt-indent (${dir})`, async () => {
      const page = await open('ui', `dir=${dir}`)
      const [one, two] = await page.evaluate(() =>
        ['place', 'region'].map(id =>
          document
            .querySelector(`.lt-columns-item[data-column-id="${id}"] .lt-columns-check`)
            .getBoundingClientRect()
            .toJSON(),
        ),
      )
      const shift = dir === 'ltr' ? two.left - one.left : one.right - two.right
      assert.equal(shift, 16)
      await page.close()
    })
  }

  test('the set filter list has a height, so it virtualizes', async () => {
    const page = await open('ui')
    const r = await page.evaluate(() => {
      const scroller = document.querySelector('.lt-set-filter .lt-list-scroller')
      return { client: scroller.clientHeight, scroll: scroller.scrollHeight }
    })
    assert.ok(r.client >= 120 && r.client < 280, `height ${r.client}`)
    assert.ok(r.scroll > r.client)
    const value = await rect(page, '.lt-set-filter-value')
    const count = await rect(page, '.lt-set-filter-count')
    assert.ok(sameRow(value, count))
    await page.close()
  })

  test('a nested filter group has an inline-start line and an indent', async () => {
    const page = await open('ui')
    const outer = await rect(page, '.lt-af-group[data-path="root"]')
    const inner = await rect(page, '.lt-af-group[data-path="root.1"]')
    assert.ok(inner.left > outer.left)
    const s = await style(page, '.lt-af-group[data-path="root.1"]')
    assert.ok(parseFloat(s['border-left-width']) >= 2)
    const fields = await page.evaluate(() =>
      [...document.querySelector('.lt-af-condition').children].map(c =>
        c.getBoundingClientRect().toJSON(),
      ),
    )
    for (const box of fields) assert.ok(sameRow(box, fields[0]), 'a condition is one row')
    await page.close()
  })

  test('the drop zone shows a chip with its remove button', async () => {
    const page = await open('ui')
    const chip = await rect(page, '.lt-drop-chip')
    const button = await rect(page, '.lt-drop-chip button')
    assert.ok(sameRow(chip, button))
    const s = await style(page, '.lt-drop-zone')
    assert.equal(s['border-top-style'], 'dashed')
    await page.close()
  })
})

describe('native controls', () => {
  test('the UI roots use the dark color scheme in dark mode', async () => {
    const page = await open('ui', 'dark')
    for (const sel of ['.lt-advanced-filter', '.lt-filter', '.lt-find', '.lt-toolbar']) {
      assert.equal((await style(page, sel))['color-scheme'], 'dark', sel)
    }
    await page.close()
  })

  for (const mode of ['light', 'dark']) {
    test(`a field has a border, and a focus ring with 3:1 (${mode})`, async () => {
      const page = await open('ui', mode === 'dark' ? 'dark' : '')
      await page.focus('.lt-quick-filter')
      await page.keyboard.type('a')
      // The Joinery input has a color transition: read the end color.
      await page.evaluate(() =>
        Promise.all(document.getAnimations().map(a => a.finished.catch(() => undefined))),
      )
      const s = await style(page, '.lt-quick-filter')
      assert.equal(s['border-top-style'], 'solid')
      assert.equal(s['outline-style'], 'solid')
      assert.ok(parseFloat(s['outline-width']) >= 2)
      const bg = await page.evaluate(() => getComputedStyle(document.body).backgroundColor)
      const ratio = await contrast(page, s['outline-color'], bg)
      assert.ok(ratio >= 3, `ratio ${ratio.toFixed(2)}`)
      await page.close()
    })
  }

  test('Apply in the advanced filter is the Joinery primary button', async () => {
    const page = await open('ui')
    const s = await style(page, '[data-action="apply"]')
    const primary = await page.evaluate(() => {
      const probe = document.createElement('div')
      probe.style.background = 'var(--primary)'
      document.body.append(probe)
      return getComputedStyle(probe).backgroundColor
    })
    assert.equal(s['background-color'], primary)
    await page.close()
  })
})

describe('charts', () => {
  // The sparkline exactly as sparkline.gts renders it: its inline color reads --chart-1.
  const sparkRows = page =>
    page.evaluate(() => {
      const host = document.createElement('div')
      const spark =
        '<svg class="lt-sparkline lt-sparkline-line" role="img" aria-label="Trend" viewBox="0 0 100 24" preserveAspectRatio="none" width="100%" height="20" style="display:block;color:var(--chart-1, currentColor)"><path d="M2,20L50,4L98,10" fill="none" stroke="currentColor"/></svg>'
      host.innerHTML = `
        <div class="lt-grid" role="grid" aria-label="Trends"><div class="lt-body" role="rowgroup">
          <div class="lt-row" role="row" aria-selected="true" id="spark-selected"><div class="lt-cell" role="gridcell">${spark}</div></div>
          <div class="lt-row" role="row" id="spark-plain" style="transform: translateY(40px)"><div class="lt-cell" role="gridcell">${spark}</div></div>
        </div></div>`
      document.body.prepend(host)
    })

  for (const mode of ['light', 'dark']) {
    test(`the sparkline in a cell has 3:1 on the cell, also on a selected row (${mode})`, async () => {
      const page = await open('ui', mode === 'dark' ? 'dark' : '')
      await sparkRows(page)
      for (const row of ['#spark-selected', '#spark-plain']) {
        const [color, bg] = await page.evaluate(
          row => [
            getComputedStyle(document.querySelector(`${row} svg`)).color,
            getComputedStyle(document.querySelector(`${row} .lt-cell`)).backgroundColor,
          ],
          row,
        )
        const ratio = await contrast(page, color, bg)
        assert.ok(ratio >= 3, `${row} ${color} on ${bg}: ${ratio.toFixed(2)}`)
      }
      await page.close()
    })
  }

  for (const mode of ['light', 'dark']) {
    test(`--lt-chart-1 to 5 have 3:1 on the background (${mode})`, async () => {
      const page = await open('ui', mode === 'dark' ? 'dark' : '')
      const colors = await page.evaluate(() =>
        [...document.querySelectorAll('.lt-sparkline')].map(s => getComputedStyle(s).color),
      )
      const bg = await page.evaluate(() => getComputedStyle(document.body).backgroundColor)
      assert.equal(colors.length, 5)
      assert.equal(new Set(colors).size, 5, 'five different colors')
      for (const color of colors) {
        const ratio = await contrast(page, color, bg)
        assert.ok(ratio >= 3, `${color}: ${ratio.toFixed(2)}`)
      }
      await page.close()
    })
  }
})

describe('contrast (axe color-contrast)', () => {
  for (const mode of ['light', 'dark']) {
    for (const dir of ['ltr', 'rtl']) {
      test(`${mode} ${dir}: no contrast violations`, async t => {
        const page = await open('ui', [mode === 'dark' ? 'dark' : '', `dir=${dir}`].join('&'))
        await page.screenshot({ path: join(out, `ui-${mode}-${dir}.png`) })
        await assertContrast(t, page, 40)
        await page.close()
      })
    }
  }
})

describe('grid parts of the ui (contract section 2)', () => {
  // A small grid root as LatticeGrid renders it with a side bar, a header slot and a floating row.
  const build = page =>
    page.evaluate(() => {
      const host = document.createElement('div')
      host.style.cssText = 'inline-size: 800px; block-size: 200px'
      host.innerHTML = `
        <div class="lt-grid-root" style="display: flex; align-items: stretch">
          <div class="lt-grid" role="grid" aria-label="Orders">
            <div class="lt-scroller"><div class="lt-sizer"><div class="lt-header" role="rowgroup">
              <div class="lt-row lt-header-row" role="row" aria-rowindex="1" style="inline-size: 300px">
                <div class="lt-header-cell" role="columnheader" aria-colindex="1" style="inline-size: 300px">
                  <span class="lt-header-label">Region</span>
                  <span class="lt-header-slot"><span class="lt-column-menu"><button class="lt-column-menu-trigger" aria-label="Region column menu">⋮</button></span></span>
                </div>
              </div>
              <div class="lt-row lt-header-row lt-floating-row" role="row" aria-rowindex="2" style="inline-size: 300px">
                <div class="lt-header-cell lt-floating-cell" role="gridcell" aria-colindex="1" style="inline-size: 300px">
                  <input class="lt-floating-filter jn-input" data-slot="input" type="text" aria-label="Filter Region" />
                </div>
              </div>
            </div></div></div>
          </div>
          <div class="lt-side-bar-region"><div class="lt-side-bar"><div class="lt-side-bar-panel">Columns</div></div></div>
          <div class="lt-overlay"></div>
        </div>`
      document.body.prepend(host)
    })

  test('the grid takes the inline space that the side bar leaves', async () => {
    const page = await open('ui')
    await build(page)
    const root = await rect(page, '.lt-grid-root')
    const grid = await rect(page, '.lt-grid-root > .lt-grid')
    const region = await rect(page, '.lt-side-bar-region')
    assert.ok(region.width > 100, `side bar ${region.width}`)
    assert.equal(grid.width + region.width, root.width)
    assert.equal(region.height, root.height)
    await page.close()
  })

  test('the header slot sits on the inline end of the header cell', async () => {
    const page = await open('ui')
    await build(page)
    const cell = await rect(page, '.lt-header-row:not(.lt-floating-row) .lt-header-cell')
    const slot = await rect(page, '.lt-header-slot')
    const pad = parseFloat((await style(page, '.lt-header-cell'))['padding-right'])
    assert.ok(Math.abs(slot.right - (cell.right - pad)) < 1, `${slot.right} vs ${cell.right}`)
    await page.close()
  })

  test('the floating filter fills its cell', async () => {
    const page = await open('ui')
    await build(page)
    const cell = await rect(page, '.lt-floating-cell')
    const input = await rect(page, '.lt-floating-filter')
    assert.ok(input.width >= cell.width - 16, `${input.width} vs ${cell.width}`)
    assert.ok(input.height < cell.height)
    await page.close()
  })
})
