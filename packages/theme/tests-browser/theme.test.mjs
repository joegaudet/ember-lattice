// The theme in a real browser: dist/lattice.css on the contract DOM (fixtures/grid.html), with
// Joinery tokens and a Joinery theme. The tests build dist/lattice.css first.
import { after, before, describe, test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdirSync, readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { chromium } from 'playwright'
import { contrast } from './contrast.mjs'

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

test('the grid root holds the grid and the 0 by 0 overlay, and is the overlay position context', async () => {
  const page = await open()
  const r = await page.evaluate(() => {
    const root = document.querySelector('.lt-grid-root')
    const grid = document.querySelector('.lt-grid')
    const overlay = document.querySelector('.lt-overlay')
    const box = overlay.getBoundingClientRect()
    return {
      parents: [grid.parentElement === root, overlay.parentElement === root],
      inGrid: grid.contains(overlay),
      offsetParent: overlay.offsetParent === root,
      size: [box.width, box.height],
      gridHeight: grid.getBoundingClientRect().height,
      rootHeight: root.getBoundingClientRect().height,
    }
  })
  assert.deepEqual(r.parents, [true, true])
  assert.equal(r.inGrid, false, 'the overlay is outside role=grid')
  assert.equal(r.offsetParent, true)
  assert.deepEqual(r.size, [0, 0])
  assert.equal(r.gridHeight, r.rootHeight, 'the grid fills the root')
  assert.equal(r.rootHeight, 300, 'the root fills its container')
  await page.close()
})

test('all rules are in @layer lattice, and all selectors have zero specificity', () => {
  const css = readFileSync(join(root, 'dist/lattice.css'), 'utf8').replace(/\/\*[\s\S]*?\*\//g, '')
  assert.match(css, /^\s*@layer joinery, lattice;/)
  // Outside the layer blocks there is only the layer order statement.
  const outside = css
    .replace(/@layer lattice \{[\s\S]*?\n\}/g, '')
    .replace('@layer joinery, lattice;', '')
  assert.equal(outside.trim(), '')
  // Keyframe stops (from, to, 50%) are not element selectors.
  const rules = css.replace(/@keyframes [\w-]+ \{[\s\S]*?\n {2}\}/g, '')
  const selectors = [...rules.matchAll(/^\s*([^@\s{}][^{}]*?)\s*\{/gm)].map(m => m[1])
  assert.ok(selectors.length > 20)
  // Split each list on the commas at depth 0 only: :where() can hold :not() or :is().
  const split = list => {
    const parts = ['']
    let depth = 0
    for (const ch of list) {
      depth += ch === '(' ? 1 : ch === ')' ? -1 : 0
      if (ch === ',' && depth === 0) parts.push('')
      else parts[parts.length - 1] += ch
    }
    return parts
  }
  for (const list of selectors)
    for (const sel of split(list)) assert.match(sel.trim(), /^:where\(/, sel)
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
        near(r.second.left, r.v.left + 120, 'second pinned')
        near(r.endBody.right, r.v.right, 'end body')
        near(r.endHeader.right, r.v.right, 'end header')
      } else {
        near(r.startBody.right, r.v.right, 'start body')
        near(r.startHeader.right, r.v.right, 'start header')
        near(r.second.right, r.v.right - 120, 'second pinned')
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

describe('server rows (contract section 7)', () => {
  const skeleton = '.lt-row[aria-busy="true"] .lt-cell[data-loading]:not([data-pinned])'
  const failed = '.lt-row[data-failed] .lt-cell[data-loading]'

  test('a skeleton cell shows a shimmer bar in --lt-skeleton-bg', async () => {
    const page = await open()
    const r = await page.evaluate(sel => {
      const cell = document.querySelector(sel)
      const bar = getComputedStyle(cell, '::after')
      return {
        token: getComputedStyle(cell).getPropertyValue('--lt-skeleton-bg').trim(),
        content: bar.content,
        width: parseFloat(bar.inlineSize),
        height: parseFloat(bar.blockSize),
        color: bar.backgroundColor,
        animation: bar.animationName,
      }
    }, skeleton)
    assert.ok(r.token.length > 0, 'the --lt-skeleton-bg token')
    assert.notEqual(r.content, 'none')
    assert.ok(r.width > 10 && r.height > 4, `bar ${r.width} x ${r.height}`)
    assert.notEqual(r.color, 'rgba(0, 0, 0, 0)')
    assert.notEqual(r.animation, 'none')
    await page.close()
  })

  test('the shimmer does not move with prefers-reduced-motion: reduce', async () => {
    const page = await open('', { reducedMotion: 'reduce' })
    const animation = await page.evaluate(
      sel => getComputedStyle(document.querySelector(sel), '::after').animationName,
      skeleton,
    )
    assert.equal(animation, 'none')
    await page.close()
  })

  test('a failed row has a still marker in --lt-failed-fg', async () => {
    const page = await open()
    const r = await page.evaluate(sel => {
      const cells = document.querySelectorAll(sel)
      const s = getComputedStyle(cells[0])
      return {
        token: s.getPropertyValue('--lt-failed-fg').trim(),
        color: s.color,
        marker: parseFloat(s.borderInlineStartWidth),
        markerColor: s.borderInlineStartColor,
        second: parseFloat(getComputedStyle(cells[1]).borderInlineStartWidth),
        animation: getComputedStyle(cells[1], '::after').animationName,
      }
    }, failed)
    assert.ok(r.token.length > 0, 'the --lt-failed-fg token')
    assert.ok(r.marker >= 3, `marker ${r.marker}px`)
    assert.equal(r.markerColor, r.color)
    assert.equal(r.second, 0, 'the marker is on the first cell only')
    assert.equal(r.animation, 'none', 'a failed row does not shimmer')
    await page.close()
  })

  for (const mode of ['light', 'dark']) {
    test(`--lt-failed-fg has 4.5:1 contrast on the row (${mode})`, async t => {
      const page = await open(mode === 'dark' ? 'dark' : '')
      const { fg, bg } = await page.evaluate(sel => {
        const s = getComputedStyle(document.querySelector(sel))
        return { fg: s.color, bg: s.backgroundColor }
      }, failed)
      const ratio = await contrast(page, fg, bg)
      t.diagnostic(`ratio ${ratio.toFixed(2)}`)
      assert.ok(ratio >= 4.5, `ratio ${ratio.toFixed(2)}`)
      await page.close()
    })
  }
})

describe('treegrid group rows', () => {
  const chevron = async (query, media) => {
    const page = await open(query, media)
    const r = await page.evaluate(() =>
      ['true', 'false'].map(expanded => {
        const cell = document.querySelector(`.lt-row[aria-expanded="${expanded}"] .lt-cell`)
        const toggle = cell.querySelector('.lt-group-toggle')
        const c = getComputedStyle(toggle, '::before')
        const s = getComputedStyle(cell)
        return {
          level: Number(cell.parentElement.getAttribute('aria-level')),
          content: c.content,
          transform: c.transform,
          line: parseFloat(c.borderInlineEndWidth),
          lineStyle: c.borderInlineEndStyle,
          lineColor: c.borderInlineEndColor,
          canvas: getComputedStyle(toggle).backgroundColor,
          paddingStart: parseFloat(s.paddingInlineStart),
          paddingLeft: parseFloat(s.paddingLeft),
          paddingRight: parseFloat(s.paddingRight),
          indent: parseFloat(s.getPropertyValue('--lt-indent')) * 16,
          label: getComputedStyle(cell.querySelector('.lt-group-label')).fontWeight,
        }
      }),
    )
    await page.close()
    return r
  }

  test('the toggle shows a chevron that turns with aria-expanded', async () => {
    const [open1, closed] = await chevron()
    for (const c of [open1, closed]) {
      assert.notEqual(c.content, 'none')
      assert.ok(c.line >= 1.5, `chevron line ${c.line}px`)
      assert.equal(c.lineStyle, 'solid')
    }
    assert.notEqual(open1.transform, closed.transform)
    assert.ok(Number(open1.label) >= 500, `label weight ${open1.label}`)
  })

  test('each aria-level indents the group cell by --lt-indent, on the inline start', async () => {
    for (const dir of ['ltr', 'rtl']) {
      const [l1, l2] = await chevron(`dir=${dir}`)
      assert.equal(l2.level - l1.level, 1)
      assert.ok(l1.indent > 0, 'the --lt-indent token')
      assert.equal(l2.paddingStart - l1.paddingStart, l1.indent, dir)
      const [start1, start2] =
        dir === 'rtl' ? [l1.paddingRight, l2.paddingRight] : [l1.paddingLeft, l2.paddingLeft]
      assert.equal(start2 - start1, l1.indent, `${dir}: the indent is on the start side`)
    }
  })

  test('the chevron points to the inline end when collapsed, also in RTL', async () => {
    const [, ltr] = await chevron('dir=ltr')
    const [, rtl] = await chevron('dir=rtl')
    assert.notEqual(ltr.transform, rtl.transform)
  })

  test('the chevron stays visible in forced colors', async () => {
    const [c] = await chevron('', { forcedColors: 'active' })
    assert.ok(c.line >= 1.5)
    assert.equal(c.lineStyle, 'solid')
    assert.notEqual(c.lineColor, c.canvas)
    assert.notEqual(c.lineColor, 'rgba(0, 0, 0, 0)')
  })

  test('screenshot of the server rows', async () => {
    const shots = {
      light: ['', {}],
      dark: ['dark', {}],
      rtl: ['dir=rtl', {}],
      forced: ['', { forcedColors: 'active' }],
    }
    for (const [name, [query, media]] of Object.entries(shots)) {
      const page = await open(query, media)
      await page.evaluate(() => (document.querySelector('.lt-scroller').scrollTop = 6 * 32))
      await page.screenshot({ path: join(out, `${name}-server-rows.png`) })
      await page.close()
    }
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
