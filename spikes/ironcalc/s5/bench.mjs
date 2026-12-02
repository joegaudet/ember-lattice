// S5 Q3: time to recalc 100k formula cells after one input change.
// IronCalc 0.9.1 has no dirty-set recalc: each setUserInput runs Model.evaluate(),
// which evaluates every formula in the workbook (base/src/evaluation.rs:498-506).
import { loadEngine } from './engine.mjs'

const N = Number(process.argv[2] ?? 100_000)
const { mod, stats } = await loadEngine()
console.log('load', stats)

const median = xs => xs.sort((a, b) => a - b)[Math.floor(xs.length / 2)]
function time(fn, runs = 11) {
  const xs = []
  for (let i = 0; i < runs; i++) {
    const t = performance.now()
    fn(i)
    xs.push(performance.now() - t)
  }
  const r = xs.map(x => +x.toFixed(1))
  return { medianMs: +median([...xs]).toFixed(1), minMs: Math.min(...r), maxMs: Math.max(...r) }
}

function shape(name, formulaFor) {
  const tNew = performance.now()
  const m = new mod.Model('bench', 'en', 'UTC', 'en')
  const newMs = performance.now() - tNew
  m.pauseEvaluation()
  const t0 = performance.now()
  m.setUserInput(0, 1, 1, '1')
  for (let r = 1; r <= N; r++) {
    m.setUserInput(0, r, 3, String(r))
    m.setUserInput(0, r, 2, formulaFor(r))
  }
  const loadMs = performance.now() - t0
  m.resumeEvaluation()
  const t1 = performance.now()
  m.evaluate()
  const firstEvalMs = performance.now() - t1
  const dependent = time(i => m.setUserInput(0, 1, 1, String(i + 2)))
  const unrelated = time(i => m.setUserInput(0, 1, 5, String(i))) // E1: no formula reads it
  const check = m.getFormattedCellValue(0, N, 2)
  // Load path: a snapshot (toBytes/fromBytes) instead of 100k setUserInput calls.
  let snap
  const toBytes = time(() => {
    snap = m.toBytes()
  }, 3)
  const fromBytes = time(() => {
    const m2 = mod.Model.fromBytes(snap, 'en')
    m2.free?.()
  }, 3)
  // Proxy for the ID->A1 adapter cost (plan 8.3): tokenize every formula once.
  const tTok = performance.now()
  for (let r = 1; r <= N; r++) mod.getTokens(formulaFor(r))
  const tokenizeAllMs = +(performance.now() - tTok).toFixed(0)
  // The send queue holds user diffs, not computed values: there is no "changed cells" list.
  m.flushSendQueue()
  m.setUserInput(0, 1, 1, '7')
  const queueBytesAfterOneEdit = m.flushSendQueue().length
  console.log(
    JSON.stringify({
      shape: name,
      N,
      newModelMs: +newMs.toFixed(1),
      setInputsPausedMs: +loadMs.toFixed(0),
      firstEvaluateMs: +firstEvalMs.toFixed(0),
      editDependentInput: dependent,
      editUnrelatedCell: unrelated,
      lastCell: check,
      snapshotBytes: snap.length,
      toBytes,
      fromBytes,
      tokenizeAllMs,
      queueBytesAfterOneEdit,
    }),
  )
}

shape('flat: B{r} = $A$1*2 + C{r}', r => `=$A$1*2+C${r}`)
shape('chain: B{r} = B{r-1} + C{r}', r => (r === 1 ? '=A1+C1' : `=B${r - 1}+C${r}`))
shape(
  'range: B{r} = SUM(C{r-9}:C{r})/$A$1 (10-cell window)',
  r => `=SUM(C${Math.max(1, r - 9)}:C${r})/$A$1`,
)
