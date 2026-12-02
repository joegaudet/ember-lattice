// S5 Q5: xlsx read, write and round trip with npm @ironcalc/wasm-xlsx.
// Part 1: a synthetic workbook with formulas, styles and merges: write, read back, compare.
// Part 2: the 221 Excel-authored files in IronCalc's own test corpus (xlsx/tests/calc_tests):
//   (a) conformance: Excel's cached values (as loaded, before evaluate) vs IronCalc's values after evaluate();
//   (b) round trip: toXlsx -> fromXlsx keeps every formula, value, merge and cell style.
import { readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { loadEngine } from './engine.mjs'

const { mod } = await loadEngine('@ironcalc/wasm-xlsx')
const { Model } = mod
const open = bytes => Model.fromXlsx(bytes, 'b', 'en', 'UTC', 'en')

function snapshot(m) {
  const out = { cells: {}, styles: {}, merges: {} }
  m.getWorksheetsProperties().forEach((ws, s) => {
    out.merges[ws.name] = JSON.stringify(m.getMergedCells(s))
    for (let c = 1; c <= 60; c++) {
      for (const r of m.getRowsWithData(s, c)) {
        const k = `${ws.name}!${c},${r}`
        out.cells[k] = [m.getCellContent(s, r, c), m.getFormattedCellValue(s, r, c)]
        out.styles[k] = JSON.stringify(m.getCellStyle(s, r, c))
      }
    }
  })
  return out
}

function diff(a, b, field) {
  const keys = new Set([...Object.keys(a[field]), ...Object.keys(b[field])])
  return [...keys].filter(k => JSON.stringify(a[field][k]) !== JSON.stringify(b[field][k]))
}

// Part 1
const m = new Model('synthetic', 'en', 'UTC', 'en')
m.setUserInput(0, 1, 1, 'Region')
m.setUserInput(0, 1, 2, 'Q1')
m.setUserInput(0, 1, 3, 'Q2')
m.setUserInput(0, 2, 1, 'East')
m.setUserInput(0, 2, 2, '100')
m.setUserInput(0, 2, 3, '120')
m.setUserInput(0, 3, 1, 'West')
m.setUserInput(0, 3, 2, '80')
m.setUserInput(0, 3, 3, '95')
m.setUserInput(0, 4, 1, 'Total')
m.setUserInput(0, 4, 2, '=SUM(B2:B3)')
m.setUserInput(0, 4, 3, '=SUM(C2:C3)')
m.setUserInput(0, 5, 2, '=XLOOKUP("West",A2:A3,C2:C3)')
m.setUserInput(0, 6, 1, 'Merged title')
m.updateRangeStyle({ sheet: 0, row: 1, column: 1, width: 3, height: 1 }, 'font.b', 'true')
m.updateRangeStyle({ sheet: 0, row: 4, column: 2, width: 2, height: 1 }, 'fill.fg_color', '#FFFF00')
m.updateRangeStyle({ sheet: 0, row: 2, column: 2, width: 2, height: 3 }, 'num_fmt', '#,##0.00')
m.mergeCells({ sheet: 0, row: 6, column: 1, width: 3, height: 1 })
const before = snapshot(m)
const bytes = m.toXlsx()
writeFileSync(new URL('../results/synthetic.xlsx', import.meta.url), bytes)
const after = snapshot(open(bytes))
const synthetic = {
  xlsxBytes: bytes.length,
  cells: Object.keys(before.cells).length,
  cellDiffs: diff(before, after, 'cells'),
  styleDiffs: diff(before, after, 'styles'),
  mergeDiffs: diff(before, after, 'merges'),
  merges: before.merges,
  sample: {
    B4: after.cells['Sheet1!2,4'],
    B5: after.cells['Sheet1!2,5'],
    A1style: JSON.parse(after.styles['Sheet1!1,1']).style,
    B4style: JSON.parse(after.styles['Sheet1!2,4']).style,
  },
}
console.log('synthetic', JSON.stringify(synthetic, null, 1))

// Part 2
const root = new URL('../vendor/IronCalc/xlsx/tests/calc_tests', import.meta.url).pathname
const files = []
;(function walk(d) {
  for (const f of readdirSync(d)) {
    const p = join(d, f)
    statSync(p).isDirectory() ? walk(p) : f.endsWith('.xlsx') && files.push(p)
  }
})(root)
const VOLATILE = /\b(RAND|RANDBETWEEN|RANDARRAY|NOW|TODAY|INFO|CELL)\(/i
let formulaCells = 0,
  mismatches = [],
  loadErrors = [],
  rtFail = []
for (const f of files) {
  let model
  try {
    model = open(readFileSync(f))
  } catch (e) {
    loadErrors.push(`${f.slice(root.length)}: ${e.message}`)
    continue
  }
  const cached = snapshot(model)
  model.evaluate()
  const ours = snapshot(model)
  for (const [k, [content, value]] of Object.entries(cached.cells)) {
    if (!content.startsWith('=') || VOLATILE.test(content)) continue
    formulaCells++
    if (ours.cells[k][1] !== value)
      mismatches.push({
        file: f.slice(root.length + 1),
        cell: k,
        formula: content,
        excel: value,
        ironcalc: ours.cells[k][1],
      })
  }
  const rt = snapshot(open(model.toXlsx()))
  const d = {
    cells: diff(ours, rt, 'cells'),
    styles: diff(ours, rt, 'styles'),
    merges: diff(ours, rt, 'merges'),
  }
  if (d.cells.length + d.styles.length + d.merges.length)
    rtFail.push({
      file: f.slice(root.length + 1),
      cells: d.cells.length,
      styles: d.styles.length,
      merges: d.merges.length,
      first: d.cells[0] ?? d.styles[0] ?? d.merges[0],
    })
}
const corpus = {
  files: files.length,
  loadErrors,
  formulaCellsCompared: formulaCells,
  mismatches: mismatches.length,
  matchPct: (100 * (1 - mismatches.length / formulaCells)).toFixed(2),
  roundTripFailures: rtFail.length,
}
console.log('corpus', JSON.stringify(corpus, null, 1))
writeFileSync(
  new URL('../results/xlsx.json', import.meta.url),
  JSON.stringify({ synthetic, corpus, mismatches, rtFail }, null, 1),
)
