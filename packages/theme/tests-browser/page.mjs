// Shared helpers for the editing, board and ui fixture tests: build the CSS, open a fixture,
// read a box and run axe color-contrast on <main>.
import { after, before } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdirSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { chromium } from 'playwright'

export const root = join(dirname(fileURLToPath(import.meta.url)), '..')
export const out = join(root, 'tests-browser/out')
const axePath = join(root, '../../test-app/node_modules/axe-core/axe.min.js')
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

/** Opens fixtures/<name>.html with a query string and emulated media. */
export async function open(name, query = '', media = {}, viewport = { width: 900, height: 700 }) {
  const page = await browser.newPage({ viewport })
  if (Object.keys(media).length) await page.emulateMedia(media)
  const url = pathToFileURL(join(root, `fixtures/${name}.html`)).href
  await page.goto(`${url}${query ? `?${query}` : ''}`)
  await page.waitForFunction(() => window.fixtureReady)
  return page
}

export const rect = (page, sel) =>
  page.evaluate(sel => document.querySelector(sel).getBoundingClientRect().toJSON(), sel)

/** The computed style of an element (or of its pseudo-element), as a plain object. */
export const style = (page, sel, pseudo = null) =>
  page.evaluate(
    ([sel, pseudo]) => {
      const s = getComputedStyle(document.querySelector(sel), pseudo)
      return Object.fromEntries([...s].map(name => [name, s.getPropertyValue(name)]))
    },
    [sel, pseudo],
  )

/** Asserts 0 axe color-contrast violations in <main>, and that axe checked some nodes. */
export async function assertContrast(t, page, minPasses) {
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
  assert.ok(r.passes >= minPasses, `only ${r.passes} nodes checked`)
}

/** True when a computed color is fully transparent. */
export const transparent = color => /^rgba\(.*,\s*0\)$/.test(color) || color === 'transparent'
