import { loadEngine } from './engine.mjs'
const { mod, stats } = await loadEngine()
console.log(stats)
const m = new mod.Model('w', 'en', 'UTC', 'en')
for (const f of [
  '=SUM(1,2)',
  '=FOOBAR()',
  '=VLOOKUP()',
  '=PMT()',
  '=TEXTSPLIT("a,b",",")',
  '=PI()',
]) {
  try {
    m.setUserInput(0, 1, 1, f)
    console.log(f, '->', JSON.stringify(m.getFormattedCellValue(0, 1, 1)))
  } catch (e) {
    console.log(f, 'THROW', e.message)
  }
}
