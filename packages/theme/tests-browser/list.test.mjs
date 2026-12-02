// The list styles in a real browser: dist/lattice.css on the list DOM (fixtures/list.html), with
// Joinery tokens and a Joinery theme. The tests build dist/lattice.css first.
import { after, before, describe, test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdirSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { chromium } from 'playwright'
import { contrast } from './contrast.mjs'

const root = join(dirname(fileURLToPath(import.meta.url)), '..')
const fixture = pathToFileURL(join(root, 'fixtures/list.html')).href
const axePath = join(root, '../../test-app/node_modules/axe-core/axe.min.js')
const out = join(root, 'tests-browser/out')
mkdirSync(out, { recursive: true })

let browser
before(async () => {
  execFileSync(process.execPath, [join(root, 'build.mjs')])
  browser = await chromium.launch()
})
after(async () => {
  await browser?.close()
})

async function open(query = '', media = {}) {
  const page = await browser.newPage({ viewport: { width: 700, height: 600 } })
  if (Object.keys(media).length) await page.emulateMedia(media)
  await page.goto(`${fixture}${query ? `?${query}` : ''}`)
  await page.waitForFunction(() => window.fixtureReady)
  return page
}

const rect = (page, sel) =>
  page.evaluate(sel => {
    const r = document.querySelector(sel).getBoundingClientRect()
    return {
      left: r.left,
      right: r.right,
      top: r.top,
      bottom: r.bottom,
      width: r.width,
      height: r.height,
    }
  }, sel)

test('the Lattice tokens resolve on .lt-list-root', async () => {
  const page = await open()
  const t = await page.evaluate(() => {
    const s = getComputedStyle(document.querySelector('.lt-list-root'))
    const v = name => s.getPropertyValue(name).trim()
    return { bg: v('--lt-bg'), background: v('--background'), selected: v('--lt-row-selected-bg') }
  })
  assert.equal(t.bg, t.background)
  assert.ok(t.selected.length > 0)
  await page.close()
})

describe('sizes', () => {
  test('the root, the list and the scroller fill the host', async () => {
    const page = await open()
    const [host, rootBox, list, scroller] = await Promise.all(
      ['#rows', '#rows .lt-list-root', '#rows .lt-list', '#rows .lt-list-scroller'].map(sel =>
        rect(page, sel),
      ),
    )
    for (const box of [rootBox, list, scroller]) {
      assert.equal(box.height, host.height)
      assert.equal(box.width, host.width)
    }
    const overflow = await page.evaluate(
      () => getComputedStyle(document.querySelector('.lt-list-scroller')).overflowY,
    )
    assert.equal(overflow, 'auto')
    await page.close()
  })

  test('a row item is absolute and as wide as the sizer', async () => {
    const page = await open()
    const r = await page.evaluate(() => {
      const sizer = document.querySelector('#rows .lt-list-sizer')
      const items = [...sizer.querySelectorAll('.lt-list-item')].slice(0, 2)
      return {
        position: getComputedStyle(items[0]).position,
        sizer: sizer.getBoundingClientRect(),
        items: items.map(i => i.getBoundingClientRect().toJSON()),
      }
    })
    assert.equal(r.position, 'absolute')
    assert.equal(r.items[0].width, r.sizer.width)
    assert.equal(r.items[0].left, r.sizer.left)
    assert.equal(r.items[1].top - r.items[0].top, 36, 'the transform places the item')
    await page.close()
  })

  for (const dir of ['ltr', 'rtl']) {
    test(`cards fill their lanes from the inline start (${dir})`, async () => {
      const page = await open(`dir=${dir}`)
      const r = await page.evaluate(() => {
        const sizer = document.querySelector('#cards .lt-list-sizer')
        return {
          sizer: sizer.getBoundingClientRect().toJSON(),
          items: [...sizer.querySelectorAll('.lt-list-item')]
            .slice(0, 3)
            .map(i => i.getBoundingClientRect().toJSON()),
        }
      })
      const lane = r.sizer.width / 3
      for (const item of r.items) assert.ok(Math.abs(item.width - lane) < 1, `${item.width}`)
      const near = (a, b, what) => assert.ok(Math.abs(a - b) < 1, `${what}: ${a} vs ${b}`)
      if (dir === 'ltr') {
        near(r.items[0].left, r.sizer.left, 'lane 0')
        near(r.items[1].left, r.sizer.left + lane, 'lane 1')
      } else {
        near(r.items[0].right, r.sizer.right, 'lane 0')
        near(r.items[1].right, r.sizer.right - lane, 'lane 1')
      }
      await page.close()
    })
  }

  test('the loading rows sit on their edge, outside the scroller', async () => {
    const page = await open()
    const [end, rowsRoot, start, cardsRoot] = await Promise.all(
      [
        '#rows .lt-list-loading[data-edge="end"]',
        '#rows .lt-list-root',
        '#cards .lt-list-loading[data-edge="start"]',
        '#cards .lt-list-root',
      ].map(sel => rect(page, sel)),
    )
    assert.equal(end.bottom, rowsRoot.bottom)
    assert.equal(end.width, rowsRoot.width)
    assert.equal(start.top, cardsRoot.top)
    assert.equal(start.width, cardsRoot.width)
    await page.close()
  })
})

describe('states', () => {
  const item = (page, sel) =>
    page.evaluate(sel => {
      const s = getComputedStyle(document.querySelector(sel))
      return {
        bg: s.backgroundColor,
        image: s.backgroundImage,
        color: s.color,
        outline: s.outlineStyle,
        width: parseFloat(s.outlineWidth),
        ring: s.outlineColor,
      }
    }, sel)

  test('the selected option has its own background', async () => {
    const page = await open()
    const plain = await item(page, '[aria-selected="false"]')
    const selected = await item(page, '[aria-selected="true"]')
    assert.notEqual(plain.bg, selected.bg)
    await page.close()
  })

  for (const mode of ['light', 'dark']) {
    test(`the focused option shows a ring with 3:1 contrast (${mode})`, async () => {
      const page = await open(mode === 'dark' ? 'dark' : '')
      await page.keyboard.press('Tab')
      const r = await item(page, '.lt-list-item:focus-visible')
      assert.equal(r.outline, 'solid')
      assert.ok(r.width >= 2)
      const bg = await page.evaluate(() => getComputedStyle(document.body).backgroundColor)
      const ratio = await contrast(page, r.ring, bg)
      assert.ok(ratio >= 3, `ratio ${ratio.toFixed(2)}`)
      await page.close()
    })
  }

  test('forced colors keeps the selected option and the focus ring visible', async () => {
    const page = await open('', { forcedColors: 'active' })
    await page.keyboard.press('Tab')
    const plain = await item(page, '[aria-selected="false"]:not(:focus)')
    const selected = await item(page, '[aria-selected="true"]')
    const focused = await item(page, '.lt-list-item:focus-visible')
    assert.notEqual(selected.image, plain.image)
    assert.equal(focused.outline, 'solid')
    assert.ok(focused.width >= 2)
    await page.screenshot({ path: join(out, 'list-forced-colors.png') })
    await page.close()
  })
})

describe('contrast (axe color-contrast)', () => {
  for (const mode of ['light', 'dark']) {
    for (const dir of ['ltr', 'rtl']) {
      test(`${mode} ${dir}: no contrast violations`, async t => {
        const page = await open([mode === 'dark' ? 'dark' : '', `dir=${dir}`].join('&'))
        await page.keyboard.press('Tab')
        await page.screenshot({ path: join(out, `list-${mode}-${dir}.png`) })
        await page.addScriptTag({ path: axePath })
        const r = await page.evaluate(async () => {
          const result = await window.axe.run(document.querySelector('main'), {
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
        t.diagnostic(`axe: ${r.passes} passes, ${r.incomplete} incomplete`)
        assert.deepEqual(r.violations, [])
        // The other items are clipped by the scroller or under a loading row (axe: incomplete).
        assert.ok(r.passes >= 12, `only ${r.passes} nodes checked`)
        await page.close()
      })
    }
  }
})
