// S5 Q1: probe each top function in the npm @ironcalc/wasm build.
// "=NAME()" gives #NAME? when the parser does not know the function. Any other result
// (a value, #ERROR! for the wrong argument count) means the function is in the registry.
// #N/IMPL means a name that parses but is not implemented.
import { writeFileSync } from 'node:fs'
import { loadEngine } from './engine.mjs'
import { TOP, EXCELJET } from './top-functions.mjs'

const { mod } = await loadEngine()
const m = new mod.Model('w', 'en', 'UTC', 'en')
const rows = TOP.map(name => {
  m.setUserInput(0, 1, 1, `=${name}()`)
  const out = m.getFormattedCellValue(0, 1, 1)
  const status = out === '#NAME?' ? 'missing' : out === '#N/IMPL' ? 'stub' : 'present'
  return { name, source: EXCELJET.includes(name) ? 'exceljet' : 'judgement', status, probe: out }
})
const present = rows.filter(r => r.status === 'present')
const missing = rows.filter(r => r.status !== 'present')
const pct = (a, b) => ((100 * a) / b).toFixed(1)
const ej = rows.filter(r => r.source === 'exceljet')
const summary = {
  total: rows.length,
  present: present.length,
  coveragePct: pct(present.length, rows.length),
  exceljetCoveragePct: pct(ej.filter(r => r.status === 'present').length, ej.length),
  missing: missing.map(r => `${r.name} (${r.status})`),
}
console.log(JSON.stringify(summary, null, 2))
const table = [
  '| Function | Source | Status | Probe result |',
  '|---|---|---|---|',
  ...rows.map(r => `| ${r.name} | ${r.source} | ${r.status} | \`${r.probe}\` |`),
].join('\n')
writeFileSync(
  new URL('../results/coverage.md', import.meta.url),
  `# IronCalc 0.9.1 coverage of the top ${rows.length} Excel functions\n\n` +
    `Command: \`volta run --node 24.11.1 node s5/coverage.mjs\`\n\n` +
    '```json\n' +
    JSON.stringify(summary, null, 2) +
    '\n```\n\n' +
    table +
    '\n',
)
