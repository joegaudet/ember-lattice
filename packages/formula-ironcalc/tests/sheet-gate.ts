// The sheet gate (plan section 9): 100k formula cells, one input change, time to `CellChange[]`.
// It times the full worker round trip: post `apply`, recalc, diff, receive the changes.
// Build first, then run: volta run --node 24.11.1 node packages/formula-ironcalc/tests/sheet-gate.ts
import { createRequire } from 'node:module'
import { monitorEventLoopDelay } from 'node:perf_hooks'
import { Worker } from 'node:worker_threads'
import { createWorkerEngine } from '../dist/index.js'
import type { PortLike } from '../dist/index.js'
import type { CellData, SheetDoc } from '@ember-lattice/formula'

const N = 100_000
const RUNS = 7
const wasmPath = createRequire(import.meta.url).resolve('@ironcalc/wasm/wasm_bg.wasm')

const SHAPES: Record<string, (r: number) => string> = {
  // B{r} = $A$1*2 + C{r}: every formula reads the edited cell.
  flat: r => `={{$c1,$r1}}*2+{{c3,r${r}}}`,
  // B{r} = SUM(C{r-9}:C{r})/$A$1: a 10-cell window, so 100k ranges.
  window: r => `=SUM({{c3,r${Math.max(1, r - 9)}:c3,r${r}}})/{{$c1,$r1}}`,
}

function doc(shape: (r: number) => string): SheetDoc {
  const rows = Array.from({ length: N }, (_, i) => `r${i + 1}`)
  const cells: CellData[] = [{ row: 'r1', col: 'c1', value: 1 }]
  for (let r = 1; r <= N; r++) {
    cells.push({ row: `r${r}`, col: 'c2', formula: shape(r) })
    cells.push({ row: `r${r}`, col: 'c3', value: r })
  }
  return { sheets: [{ id: 's1', name: 'Sheet1', rows, cols: ['c1', 'c2', 'c3'], cells }] }
}

const stats = (ms: number[]) => {
  const sorted = [...ms].sort((a, b) => a - b)
  return { medianMs: +sorted[sorted.length >> 1]!.toFixed(1), minMs: +sorted[0]!.toFixed(1) }
}

const results = []
for (const [name, shape] of Object.entries(SHAPES)) {
  const worker = new Worker(new URL('./worker-entry.ts', import.meta.url), { argv: [wasmPath] })
  const port: PortLike = {
    postMessage: m => worker.postMessage(m),
    addEventListener: (_t, fn) => worker.on('message', data => fn({ data })),
  }
  const engine = createWorkerEngine(port)
  let t = performance.now()
  await engine.load(doc(shape))
  const loadMs = performance.now() - t
  let value = 1
  const edit = async () => {
    value++
    const start = performance.now()
    const changes = await engine.apply([
      { type: 'setCell', sheet: 's1', row: 'r1', col: 'c1', value },
    ])
    return { ms: performance.now() - start, changes: changes.length }
  }
  // The longest stall of this (page) thread while the edits run: "UI never blocks".
  const stall = async (runs: { ms: number; changes: number }[]) => {
    const h = monitorEventLoopDelay({ resolution: 1 })
    h.enable()
    for (let i = 0; i < RUNS; i++) runs.push(await edit())
    h.disable()
    return +(h.max / 1e6).toFixed(1)
  }
  const all: { ms: number; changes: number }[] = []
  const allStallMs = await stall(all)
  const viewport = {
    sheet: 's1',
    rows: Array.from({ length: 50 }, (_, i) => `r${i + 1}`),
    cols: ['c1', 'c2', 'c3'],
  }
  t = performance.now()
  await engine.watch([viewport])
  const watchMs = performance.now() - t
  const view: { ms: number; changes: number }[] = []
  const viewStallMs = await stall(view)
  results.push({
    shape: name,
    formulaCells: N,
    loadMs: Math.round(loadMs),
    allCells: { ...stats(all.map(r => r.ms)), changes: all[0]!.changes, maxStallMs: allStallMs },
    viewport50x3: {
      ...stats(view.map(r => r.ms)),
      changes: view[0]!.changes,
      watchMs: Math.round(watchMs),
      maxStallMs: viewStallMs,
    },
  })
  await worker.terminate()
}
console.log(JSON.stringify(results, null, 2))
