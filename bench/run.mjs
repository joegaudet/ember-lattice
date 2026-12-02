#!/usr/bin/env node
//
// The Lattice bench harness (spike S11, ADR 0008).
//
//   node bench/run.mjs --url <url> [--compare <url>] [--baseline <file>]
//                      [--runs 5] [--throttle 4] [--threshold 0.1] [--out bench/results]
//
// The page at <url> must expose `window.__latticeBench = { scenarios, run(name) }`. For each
// run (5 by default) and each scenario, the harness loads a fresh page with fixed CPU
// throttling and measures:
//
//   wallMs      the time of `run(name)`
//   longTasks   the count of long tasks (over 50 ms) while it runs
//   frames      the count of animation frames while it runs
//   heapBytes   the used JS heap after the run, after a garbage collection
//
// It keeps the median of each metric and writes bench/results/<date>.json.
//
// With --compare (the AG Grid page), it alternates the two URLs in each run and also writes
// ratios (url / compare). With --baseline, it compares the ratios (or, with no --compare, the
// medians) with the baseline file. It exits 1 when a metric is more than 10% worse.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))

// Metrics where less is better. Frames are not gated: more frames can mean a smoother
// scenario or a longer one, so only the scenario knows the good direction.
const GATED = ['wallMs', 'longTasks', 'heapBytes']
const METRICS = ['wallMs', 'longTasks', 'frames', 'heapBytes']

export const median = values => {
  const sorted = [...values].sort((a, b) => a - b)
  const mid = Math.floor(sorted.length / 2)
  return sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
}

// Add 1 to each side, so a count of 0 in the baseline gives a ratio. For times and bytes the
// 1 has no effect. A long task where the baseline had none gives 2, a regression.
const ratio = (value, reference) => (value + 1) / (reference + 1)

/** The gated metrics of `current` that are more than `threshold` worse than `baseline`. */
export const regressions = (current, baseline, threshold) =>
  Object.entries(current).flatMap(([scenario, metrics]) =>
    baseline[scenario] === undefined
      ? []
      : GATED.map(metric => ({
          scenario,
          metric,
          value: metrics[metric],
          baseline: baseline[scenario][metric],
          ratio: ratio(metrics[metric], baseline[scenario][metric]),
        })).filter(found => found.ratio > 1 + threshold),
  )

// Runs in the page: one scenario, with its long tasks and frames.
async function measureInPage(name) {
  let longTasks = 0
  const observer = new PerformanceObserver(list => (longTasks += list.getEntries().length))
  observer.observe({ type: 'longtask' })
  let frames = 0
  let counting = true
  const tick = () => {
    if (!counting) return
    frames++
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)
  // Start in a timer task: Chrome does not report the CDP evaluate task as a long task.
  await new Promise(done => setTimeout(done, 0))
  const start = performance.now()
  await window.__latticeBench.run(name)
  const wallMs = performance.now() - start
  counting = false
  // A long task entry comes after its task ends. Wait one task, then take what is left.
  await new Promise(done => setTimeout(done, 0))
  longTasks += observer.takeRecords().length
  observer.disconnect()
  return { wallMs, longTasks, frames }
}

async function measure(context, url, name, throttle) {
  const page = await context.newPage()
  try {
    const cdp = await context.newCDPSession(page)
    await cdp.send('Emulation.setCPUThrottlingRate', { rate: throttle })
    await page.goto(url)
    await page.waitForFunction(() => window.__latticeBench, null, { timeout: 60_000 })
    const metrics = await page.evaluate(measureInPage, name)
    // performance.memory is coarse in Chrome, so ask CDP for the heap after a GC.
    await cdp.send('HeapProfiler.collectGarbage')
    const { usedSize } = await cdp.send('Runtime.getHeapUsage')
    return { ...metrics, heapBytes: usedSize }
  } finally {
    await page.close()
  }
}

const medians = samples =>
  Object.fromEntries(
    Object.entries(samples).map(([name, list]) => [
      name,
      Object.fromEntries(METRICS.map(metric => [metric, median(list.map(s => s[metric]))])),
    ]),
  )

/** Runs the bench and returns the result object that the harness writes. */
export async function bench({ url, compare, runs = 5, throttle = 4, log = () => {} }) {
  const { chromium } = await import('playwright')
  const browser = await chromium.launch()
  try {
    const context = await browser.newContext()
    const page = await context.newPage()
    await page.goto(url)
    await page.waitForFunction(() => window.__latticeBench, null, { timeout: 60_000 })
    const names = await page.evaluate(() => window.__latticeBench.scenarios)
    await page.close()

    const urls = compare ? [url, compare] : [url]
    const samples = urls.map(() => Object.fromEntries(names.map(name => [name, []])))
    // Alternate the URLs in each run, so drift on the runner hits both sides the same.
    for (let run = 1; run <= runs; run++) {
      for (const name of names) {
        for (const [i, target] of urls.entries()) {
          samples[i][name].push(await measure(context, target, name, throttle))
        }
      }
      log(`run ${run}/${runs} done`)
    }

    const result = {
      date: new Date().toISOString(),
      url,
      runs,
      throttle,
      scenarios: medians(samples[0]),
    }
    if (compare) {
      result.compare = compare
      result.compareScenarios = medians(samples[1])
      result.ratios = Object.fromEntries(
        names.map(name => [
          name,
          Object.fromEntries(
            METRICS.map(metric => [
              metric,
              ratio(result.scenarios[name][metric], result.compareScenarios[name][metric]),
            ]),
          ),
        ]),
      )
    }
    return result
  } finally {
    await browser.close()
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2)
  const option = (name, fallback) => {
    const i = args.indexOf(name)
    return i === -1 ? fallback : args[i + 1]
  }
  const url = option('--url')
  if (!url) {
    process.stderr.write(
      'usage: node bench/run.mjs --url <url> [--compare <url>] [--baseline <file>]\n' +
        '         [--runs 5] [--throttle 4] [--threshold 0.1] [--out bench/results]\n',
    )
    process.exit(2)
  }
  const log = line => process.stdout.write(`${line}\n`)
  const result = await bench({
    url,
    compare: option('--compare'),
    runs: Number(option('--runs', 5)),
    throttle: Number(option('--throttle', 4)),
    log,
  })

  const outDir = option('--out', join(HERE, 'results'))
  mkdirSync(outDir, { recursive: true })
  const file = join(outDir, `${result.date.replace(/[:.]/g, '-')}.json`)
  writeFileSync(file, `${JSON.stringify(result, null, 2)}\n`)
  log(`wrote ${file}`)
  for (const [name, metrics] of Object.entries(result.scenarios)) {
    const ratios = result.ratios?.[name]
    log(
      `${name}: ${metrics.wallMs.toFixed(1)} ms, ${metrics.longTasks} long tasks, ` +
        `${metrics.frames} frames, ${(metrics.heapBytes / 1e6).toFixed(1)} MB` +
        (ratios ? ` (ratio to compare: ${ratios.wallMs.toFixed(2)} wall)` : ''),
    )
  }

  const baselineFile = option('--baseline')
  if (baselineFile) {
    const baseline = JSON.parse(readFileSync(baselineFile, 'utf8'))
    // Ratios when both sides have them: they hold on runners of different speeds.
    const [current, reference] =
      result.ratios && baseline.ratios
        ? [result.ratios, baseline.ratios]
        : [result.scenarios, baseline.scenarios ?? {}]
    const found = regressions(current, reference, Number(option('--threshold', 0.1)))
    for (const r of found) {
      log(
        `REGRESSION ${r.scenario} ${r.metric}: ${r.value} vs ${r.baseline} (x${r.ratio.toFixed(2)})`,
      )
    }
    if (found.length) process.exit(1)
    log('no regressions against the baseline')
  }
}
