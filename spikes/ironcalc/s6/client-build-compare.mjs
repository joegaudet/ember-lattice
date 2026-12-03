// S6: does the client build (npm @ironcalc/wasm, wasm32-unknown-unknown) give the same results as the
// WASI shim? The npm API has no raw value getter, so this compares formatted values.
// Run after s6/node-run.mjs: volta run --node 24.11.1 node s6/client-build-compare.mjs
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { loadEngine } from '../s5/engine.mjs'

const fx = JSON.parse(readFileSync(new URL('./fixture.json', import.meta.url), 'utf8'))
const wasi = JSON.parse(readFileSync(new URL('../results/s6-node.json', import.meta.url), 'utf8'))
const { mod } = await loadEngine()
const m = new mod.Model('book', 'en', 'UTC', 'en')
m.pauseEvaluation()
fx.sheets.forEach(() => m.newSheet())
fx.sheets.forEach((s, i) => m.renameSheet(i + 1, s))
for (const [n, f] of fx.names) m.newDefinedName(n, null, f)
for (const [s, r, c, v] of fx.cells) m.setUserInput(s + 1, r, c, v)
const g = fx.generated
for (let r = 1; r <= g.rows; r++) m.setUserInput(g.sheet + 1, r, g.col, g.formula)
m.resumeEvaluation()
m.evaluate()
const before = fx.expect.map(([s, r, c]) => m.getFormattedCellValue(s + 1, r, c))
const fmts = []
for (let r = 1; r <= g.rows; r++) fmts.push(m.getFormattedCellValue(g.sheet + 1, r, g.col))
const sha = createHash('sha256').update(fmts.join('\n')).digest('hex')
const [es, er, ec, ev] = fx.edit
m.setUserInput(es + 1, er, ec, ev)
const after = fx.expectAfterEdit.map(([s, r, c]) => m.getFormattedCellValue(s + 1, r, c))
const diffs = before.map((v, i) => [v, wasi.before[i][3]]).filter(([a, b]) => a !== b)
const result = {
  fixtureDiffs: diffs,
  afterSame: JSON.stringify(after) === JSON.stringify(wasi.after.map(x => x[3])),
  generatedFormattedSame: sha === wasi.generatedFormattedSha256,
}
console.log(JSON.stringify(result))
if (diffs.length || !result.afterSame || !result.generatedFormattedSame) process.exit(1)
