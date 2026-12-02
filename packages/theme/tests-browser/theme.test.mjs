// The theme in a real browser: dist/lattice.css on the contract DOM (fixtures/grid.html), with
// Joinery tokens and a Joinery theme. The tests build dist/lattice.css first.
import { after, before, describe, test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdirSync, readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { chromium } from 'playwright'

const root = join(dirname(fileURLToPath(import.meta.url)), '..')
const fixture = pathToFileURL(join(root, 'fixtures/grid.html')).href
const axePath = join(root, '../../test-app/node_modules/axe-core/axe.min.js')
const out = join(root, 'tests-browser/out')
mkdirSync(out, { recursive: true })

let browser
before(async () => {
  // dist/ is not in git. Build it, so the tests never run on old or missing CSS.
  execFileSync(process.execPath, [join(root, 'build.mjs')])
  browser = await chromium.launch()
})
after(async () => {
  await browser?.close()
})

async function open(query = '', media = {}) {
  const page = await browser.newPage({ viewport: { width: 700, height: 400 } })
  if (Object.keys(media).length) await page.emulateMedia(media)
  await page.goto(`${fixture}${query ? `?${query}` : ''}`)
  await page.waitForFunction(() => window.fixtureReady)
  return page
}

// The scroll viewport of the scroller, without its scrollbars.
const viewport = s => {
  const r = s.getBoundingClientRect()
  const left = r.left + s.clientLeft
  return { left, right: left + s.clientWidth, top: r.top + s.clientTop }
}

async function contrastViolations(page) {
  await page.addScriptTag({ path: axePath })
  return page.evaluate(async () => {
    const result = await window.axe.run(document.querySelector('.lt-grid'), {
      runOnly: ['color-contrast'],
    })
    const count = list => list.reduce((sum, rule) => sum + rule.nodes.length, 0)
    return {
      violations: result.violations.flatMap(v =>
        v.nodes.map(n => `${n.target}: ${n.failureSummary}`),
      ),
      passes: count(result.passes),
      incomplete: count(result.incomplete),
    }
  })
}

describe('tokens', () => {
  test('the Lattice tokens resolve to Joinery values', async () => {
    const page = await open()
    const t = await page.evaluate(() => {
      const s = getComputedStyle(document.querySelector('.lt-grid'))
      const v = name => s.getPropertyValue(name).trim()
      return {
        rowHeight: v('--lt-row-height'),
        headerHeight: v('--lt-header-height'),
        bg: v('--lt-bg'),
        background: v('--background'),
        ring: v('--lt-focus-ring'),
        selected: v('--lt-row-selected-bg'),
        handle: v('--lt-resize-handle'),
      }
    })
    assert.equal(t.rowHeight, '32px')
    assert.equal(t.headerHeight, '32px')
    assert.equal(t.bg, t.background)
    assert.match(t.ring, /oklch\(/)
    assert.ok(t.selected.length > 0)
    assert.ok(t.handle.startsWith('oklch'), t.handle)
    await page.close()
  })
})

test('all rules are in @layer lattice, and all selectors have zero specificity', () => {
  const css = readFileSync(join(root, 'dist/lattice.css'), 'utf8').replace(/\/\*[\s\S]*?\*\//g, '')
  assert.match(css, /^\s*@layer joinery, lattice;/)
  // Outside the layer blocks there is only the layer order statement.
  const outside = css
    .replace(/@layer lattice \{[\s\S]*?\n\}/g, '')
    .replace('@layer joinery, lattice;', '')
  assert.equal(outside.trim(), '')
  const selectors = [...css.matchAll(/^\s*([^@\s{}][^{}]*?)\s*\{/gm)].map(m => m[1])
  assert.ok(selectors.length > 20)
  for (const list of selectors)
    for (const sel of list.split(/,\s*(?![^()]*\))/)) assert.match(sel.trim(), /^:where\(/, sel)
})

describe('density', () => {
  for (const [density, height] of [
    ['compact', 28],
    ['normal', 32],
    ['comfortable', 40],
  ]) {
    test(`${density} rows are ${height}px high`, async () => {
      const page = await open(`density=${density}`)
      const h = await page.evaluate(() => ({
        body: document.querySelector('.lt-body .lt-row').getBoundingClientRect().height,
        header: document.querySelector('.lt-header-row').getBoundingClientRect().height,
        cell: document.querySelector('.lt-body .lt-cell').getBoundingClientRect().height,
      }))
      assert.equal(h.body, height)
      assert.equal(h.header, height)
      assert.equal(h.cell, height)
      await page.close()
    })
  }
})

describe('sticky layout', () => {
  for (const dir of ['ltr', 'rtl']) {
    test(`pinned cells stay at both edges after a horizontal scroll (${dir})`, async () => {
      const page = await open(`dir=${dir}`)
      const r = await page.evaluate(
        async ([dir, vp]) => {
          const viewport = eval(`(${vp})`)
          const s = document.querySelector('.lt-scroller')
          s.scrollLeft = dir === 'rtl' ? -800 : 800
          await new Promise(requestAnimationFrame)
          const v = viewport(s)
          const rect = sel => document.querySelector(sel).getBoundingClientRect()
          return {
            scrolled: Math.abs(s.scrollLeft),
            v,
            startBody: rect('.lt-body .lt-row [data-column-id="select"]'),
            startHeader: rect('.lt-header-row [data-column-id="select"]'),
            endBody: rect('.lt-body .lt-row [data-column-id="total"]'),
            endHeader: rect('.lt-header-row [data-column-id="total"]'),
            second: rect('.lt-body .lt-row [data-column-id="id"]'),
          }
        },
        [dir, viewport.toString()],
      )
      assert.equal(r.scrolled, 800)
      const near = (a, b, what) => assert.ok(Math.abs(a - b) < 1, `${what}: ${a} vs ${b}`)
      if (dir === 'ltr') {
        near(r.startBody.left, r.v.left, 'start body')
        near(r.startHeader.left, r.v.left, 'start header')
        near(r.second.left, r.v.left + 60, 'second pinned')
        near(r.endBody.right, r.v.right, 'end body')
        near(r.endHeader.right, r.v.right, 'end header')
      } else {
        near(r.startBody.right, r.v.right, 'start body')
        near(r.startHeader.right, r.v.right, 'start header')
        near(r.second.right, r.v.right - 60, 'second pinned')
        near(r.endBody.left, r.v.left, 'end body')
        near(r.endHeader.left, r.v.left, 'end header')
      }
      await page.screenshot({ path: join(out, `scrolled-${dir}.png`) })
      await page.close()
    })
  }

  test('the header stays at the top after a vertical scroll to the end', async () => {
    const page = await open()
    const r = await page.evaluate(async vp => {
      const viewport = eval(`(${vp})`)
      const s = document.querySelector('.lt-scroller')
      s.scrollTop = s.scrollHeight
      await new Promise(requestAnimationFrame)
      const rows = document.querySelectorAll('.lt-header-row')
      const top = viewport(s).top
      // The element at the top of the view, below the two header rows, must be a body cell.
      const probe = document.elementFromPoint(
        viewport(s).left + 200,
        top + rows[0].offsetHeight * 2 + 2,
      )
      return {
        top,
        group: rows[0].getBoundingClientRect().top,
        leaf: rows[1].getBoundingClientRect().top,
        height: rows[0].getBoundingClientRect().height,
        probe: probe?.className,
        headerOnTop: document
          .elementFromPoint(viewport(s).left + 200, top + 2)
          ?.closest('.lt-header'),
      }
    }, viewport.toString())
    assert.ok(Math.abs(r.group - r.top) < 1, `group row at ${r.group}, view top ${r.top}`)
    assert.ok(Math.abs(r.leaf - (r.top + r.height)) < 1, 'leaf row under the group row')
    assert.ok(r.headerOnTop, 'the header paints above the body rows')
    assert.equal(r.probe, 'lt-cell')
    await page.close()
  })
})

describe('presets', () => {
  const borders = async query => {
    const page = await open(query)
    const b = await page.evaluate(() => {
      const s = getComputedStyle(document.querySelector('.lt-body .lt-cell:not([data-pinned])'))
      return { block: s.borderBlockEndWidth, inline: s.borderInlineEndWidth }
    })
    await page.close()
    return b
  }

  test('borders: none, rows and cells', async () => {
    assert.deepEqual(await borders('borders=none'), { block: '0px', inline: '0px' })
    assert.deepEqual(await borders('borders=rows'), { block: '1px', inline: '0px' })
    assert.deepEqual(await borders('borders=cells'), { block: '1px', inline: '1px' })
  })

  test('sheet has grid lines', async () => {
    assert.deepEqual(await borders('preset=sheet&borders=none'), { block: '1px', inline: '1px' })
  })

  test('zebra stripes every second row, and only with data-lt-zebra', async () => {
    const bgs = async query => {
      const page = await open(query)
      const r = await page.evaluate(() =>
        [...document.querySelectorAll('.lt-body .lt-row')]
          .slice(0, 4)
          .map(row => getComputedStyle(row.querySelector('.lt-cell')).backgroundColor),
      )
      await page.close()
      return r
    }
    const plain = await bgs('')
    assert.equal(new Set(plain).size, 1)
    const zebra = await bgs('zebra')
    assert.notEqual(zebra[0], zebra[1])
    assert.equal(zebra[0], zebra[2])
    assert.equal(zebra[1], zebra[3])
  })

  test('the selected row has its own background', async () => {
    const page = await open()
    const [plain, selected] = await page.evaluate(() =>
      ['.lt-body .lt-row:not([aria-selected])', '.lt-body .lt-row[aria-selected="true"]'].map(
        sel => getComputedStyle(document.querySelector(`${sel} .lt-cell`)).backgroundColor,
      ),
    )
    assert.notEqual(plain, selected)
    await page.close()
  })
})

describe('focus and the resize handle', () => {
  const focusRing = async media => {
    const page = await open('', media)
    await page.keyboard.press('Tab')
    const r = await page.evaluate(() => {
      const cell = document.activeElement
      const s = getComputedStyle(cell)
      return {
        active: cell.matches('.lt-cell[tabindex="0"]:focus-visible'),
        style: s.outlineStyle,
        width: parseFloat(s.outlineWidth),
        color: s.outlineColor,
        bg: s.backgroundColor,
      }
    })
    await page.close()
    return r
  }

  test('the active cell shows a focus ring', async () => {
    const r = await focusRing()
    assert.ok(r.active)
    assert.equal(r.style, 'solid')
    assert.ok(r.width >= 2)
    assert.notEqual(r.color, r.bg)
  })

  for (const mode of ['light', 'dark']) {
    test(`the focus ring has 3:1 contrast with the cell (${mode})`, async () => {
      const page = await open(mode === 'dark' ? 'dark' : '')
      await page.keyboard.press('Tab')
      const ratio = await page.evaluate(() => {
        // A canvas turns any CSS color into sRGB bytes.
        const ctx = document.createElement('canvas').getContext('2d')
        const lum = color => {
          ctx.clearRect(0, 0, 1, 1)
          ctx.fillStyle = color
          ctx.fillRect(0, 0, 1, 1)
          const [r, g, b] = [...ctx.getImageData(0, 0, 1, 1).data].map(c => {
            const v = c / 255
            return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4
          })
          return 0.2126 * r + 0.7152 * g + 0.0722 * b
        }
        const s = getComputedStyle(document.activeElement)
        const [a, b] = [lum(s.outlineColor), lum(s.backgroundColor)].sort((x, y) => y - x)
        return (a + 0.05) / (b + 0.05)
      })
      assert.ok(ratio >= 3, `ratio ${ratio.toFixed(2)}`)
      await page.close()
    })
  }

  test('the focus ring stays in forced colors', async () => {
    const r = await focusRing({ forcedColors: 'active' })
    assert.ok(r.active)
    assert.equal(r.style, 'solid')
    assert.ok(r.width >= 2)
    assert.notEqual(r.color, r.bg)
  })

  test('the resize handle shows on hover and on focus only', async () => {
    const page = await open()
    const handle = '.lt-header-row [data-column-id="c0"] .lt-resize-handle'
    const opacity = () =>
      page.evaluate(sel => getComputedStyle(document.querySelector(sel)).opacity, handle)
    assert.equal(await opacity(), '0')
    await page.hover('.lt-header-row [data-column-id="c0"]')
    assert.equal(await opacity(), '1')
    await page.mouse.move(0, 0)
    await page.focus(handle)
    await page.keyboard.press('Shift') // a key press makes the focus visible
    assert.equal(await opacity(), '1')
    await page.close()
  })

  test('forced colors keeps the selected row and the borders visible', async () => {
    const page = await open('', { forcedColors: 'active' })
    const r = await page.evaluate(() => {
      const sel = getComputedStyle(document.querySelector('[aria-selected="true"] .lt-cell'))
      const cell = getComputedStyle(document.querySelector('.lt-body .lt-cell:not([data-pinned])'))
      const plain = getComputedStyle(document.querySelector('.lt-body .lt-row .lt-cell'))
      const pinned = getComputedStyle(
        document.querySelector('[aria-selected="true"] .lt-cell[data-pinned="end"]'),
      )
      return {
        pinnedOpaque: !/rgba\(.*, 0(\.\d+)?\)$/.test(pinned.backgroundColor),
        selected: sel.backgroundImage,
        plain: plain.backgroundImage,
        plainBg: plain.backgroundColor,
        border: cell.borderBlockEndColor,
        borderWidth: cell.borderBlockEndWidth,
      }
    })
    assert.notEqual(r.selected, r.plain)
    assert.ok(r.pinnedOpaque, 'the selected pinned cell is opaque')
    assert.equal(r.borderWidth, '1px')
    assert.notEqual(r.border, r.plainBg)
    await page.screenshot({ path: join(out, 'forced-colors.png') })
    await page.close()
  })
})

describe('contrast (axe color-contrast)', () => {
  const presets = {
    normal: '',
    compact: 'density=compact',
    comfortable: 'density=comfortable',
    'borders-none': 'borders=none',
    'borders-cells': 'borders=cells',
    zebra: 'zebra',
    sheet: 'preset=sheet',
    rtl: 'dir=rtl',
  }
  for (const mode of ['light', 'dark']) {
    for (const [name, query] of Object.entries(presets)) {
      test(`${mode} ${name}: no contrast violations`, async t => {
        const q = [query, mode === 'dark' ? 'dark' : ''].filter(Boolean).join('&')
        const page = await open(q)
        await page.keyboard.press('Tab')
        await page.screenshot({ path: join(out, `${mode}-${name}.png`) })
        const r = await contrastViolations(page)
        t.diagnostic(`axe: ${r.passes} passes, ${r.incomplete} incomplete`)
        assert.deepEqual(r.violations, [])
        // axe must check the cells, not put them all in "incomplete".
        assert.ok(r.passes > 100, `only ${r.passes} nodes checked`)
        await page.close()
      })
    }
  }
})
