// S5 Q3: a small workbook in the npm @ironcalc/wasm build.
// Run: volta run --node 24.11.1 node --test s5/workbook.test.mjs
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { loadEngine } from './engine.mjs'

const { mod } = await loadEngine()

function build() {
  const m = new mod.Model('book', 'en', 'UTC', 'en')
  m.renameSheet(0, 'Data')
  m.newSheet()
  m.renameSheet(1, 'Calc')
  // Data!A1:C4: a price table.
  const rows = [
    ['sku', 'name', 'price'],
    ['A1', 'Apple', '1.5'],
    ['B2', 'Banana', '0.25'],
    ['C3', 'Cherry', '4'],
  ]
  rows.forEach((r, i) => r.forEach((v, j) => m.setUserInput(0, i + 1, j + 1, v)))
  m.newDefinedName('Prices', null, 'Data!$C$2:$C$4')
  const f = {
    A1: '=SUM(Data!C2:C4)',
    A2: '=VLOOKUP("B2",Data!A2:C4,3,FALSE)',
    A3: '=XLOOKUP("Cherry",Data!B2:B4,Data!C2:C4)',
    A4: '=IF(A1>5,"big","small")',
    A5: '=DATE(2026,12,1)',
    A6: '=YEAR(EDATE(DATE(2026,12,1),2))',
    A7: '=NETWORKDAYS(DATE(2026,12,1),DATE(2026,12,31))',
    A8: '=SUM(Prices)',
    A9: '=COUNTIF(Prices,">1")',
    A10: '=TEXT(DATE(2026,12,1),"yyyy-mm-dd")',
    A11: '=ROUND(PMT(0.05/12,360,-300000),2)',
    A12: '=SUMPRODUCT(Data!C2:C4,{1;2;3})',
    A13: '=INDEX(Data!B2:B4,MATCH(4,Data!C2:C4,0))',
    A14: '=TEXTJOIN("-",TRUE,Data!A2:A4)',
    A15: '=LET(x,2,x*x)',
  }
  for (const [ref, formula] of Object.entries(f))
    m.setUserInput(1, Number(ref.slice(1)), 1, formula)
  return m
}

const val = (m, row) => m.getFormattedCellValue(1, row, 1)

test('formulas give Excel results', () => {
  const m = build()
  const expected = [
    '5.75',
    '0.25',
    '4',
    'big',
    '12/1/2026',
    '2027',
    '23',
    '5.75',
    '2',
    '2026-12-01',
    '1610.46',
    '14',
    'Cherry',
    'A1-B2-C3',
    '4',
  ]
  const got = expected.map((_, i) => val(m, i + 1))
  console.log(JSON.stringify(got))
  assert.deepEqual(got, expected)
})

test('an input change recalcs dependents across sheets and names', () => {
  const m = build()
  m.setUserInput(0, 4, 3, '10') // Cherry price 4 -> 10
  assert.equal(val(m, 1), '11.75')
  assert.equal(val(m, 4), 'big')
  assert.equal(val(m, 8), '11.75')
  assert.equal(val(m, 13), '#N/A')
})

test('a LAMBDA in a defined name acts as a user function', () => {
  const m = build()
  m.newDefinedName('DOUBLE', null, '=LAMBDA(x,x*2)')
  m.setUserInput(1, 20, 1, '=DOUBLE(21)')
  assert.equal(val(m, 20), '42')
})
