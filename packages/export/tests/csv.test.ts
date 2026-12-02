import { describe, expect, it } from 'vitest'
import fc from 'fast-check'
import { toCsv } from '../src/csv.ts'
import type { ExportSheet } from '../src/sheet.ts'

const cell = (
  text: string,
  value: ExportSheet['rows'][number]['cells'][number]['value'] = text,
) => ({
  value,
  text,
})

function sheetOf(header: string[], rows: string[][]): ExportSheet {
  return {
    columns: header.map((h, i) => ({ id: `c${i}`, header: h, width: 100 })),
    headerGroups: [],
    rows: rows.map((r, i) => ({ id: `r${i}`, level: 0, group: false, cells: r.map(t => cell(t)) })),
  }
}

/** An RFC 4180 reader, for the round trip. */
function parseCsv(text: string, delimiter = ','): string[][] {
  const rows: string[][] = []
  let row: string[] = []
  let field = ''
  let quoted = false
  const endField = () => {
    row.push(field)
    field = ''
  }
  for (let i = 0; i < text.length; i++) {
    const ch = text[i]!
    if (quoted) {
      if (ch === '"' && text[i + 1] === '"') {
        field += '"'
        i++
      } else if (ch === '"') quoted = false
      else field += ch
    } else if (ch === '"') quoted = true
    else if (ch === delimiter) endField()
    else if (ch === '\r' && text[i + 1] === '\n') {
      endField()
      rows.push(row)
      row = []
      i++
    } else field += ch
  }
  if (field !== '' || row.length > 0) {
    endField()
    rows.push(row)
  }
  return rows
}

describe('toCsv', () => {
  it('writes the header and the rows, and quotes as RFC 4180 says', () => {
    const csv = toCsv(
      sheetOf(
        ['Name', 'Note'],
        [
          ['a,b', 'say "hi"'],
          ['line\nbreak', 'x'],
        ],
      ),
    )
    expect(csv).toBe('Name,Note\r\n"a,b","say ""hi"""\r\n"line\nbreak",x\r\n')
  })

  it('takes a delimiter, an end of line and a BOM', () => {
    const csv = toCsv(sheetOf(['A', 'B'], [['1;2', '3']]), { delimiter: ';', eol: '\n', bom: true })
    expect(csv).toBe('\uFEFFA;B\n"1;2";3\n')
  })

  it('writes the header groups above the leaf header, and the totals row last', () => {
    const sheet = sheetOf(['Q1', 'Q2', 'Name'], [['1', '2', 'x']])
    sheet.headerGroups = [[{ label: 'Sales', start: 0, span: 2 }]]
    sheet.totals = [cell('1', 1), cell('2', 2), cell('Total')]
    expect(toCsv(sheet)).toBe('Sales,,\r\nQ1,Q2,Name\r\n1,2,x\r\n1,2,Total\r\n')
  })

  it('guards text that a spreadsheet reads as a formula, but not real numbers', () => {
    const sheet = sheetOf(['A'], [['=1+1'], ['+x'], ['-y'], ['@SUM(A1)'], ['\tx'], ['\rx'], ['ok']])
    sheet.rows.push({ id: 'n', level: 0, group: false, cells: [cell('-5', -5)] })
    expect(parseCsv(toCsv(sheet)).map(r => r[0])).toEqual([
      'A',
      "'=1+1",
      "'+x",
      "'-y",
      "'@SUM(A1)",
      "'\tx",
      "'\rx",
      'ok',
      '-5',
    ])
    expect(parseCsv(toCsv(sheet, { safe: false }))[1]).toEqual(['=1+1'])
  })

  it('round trip: a reader gets back each header and cell text (safe off)', () => {
    const text = fc.string({ unit: 'binary' })
    fc.assert(
      fc.property(
        fc
          .integer({ min: 1, max: 4 })
          .chain(cols =>
            fc.tuple(
              fc.array(text, { minLength: cols, maxLength: cols }),
              fc.array(fc.array(text, { minLength: cols, maxLength: cols }), { maxLength: 6 }),
            ),
          ),
        fc.constantFrom(',', ';', '\t'),
        ([header, rows], delimiter) => {
          const csv = toCsv(sheetOf(header, rows), { safe: false, delimiter })
          expect(parseCsv(csv, delimiter)).toEqual([header, ...rows])
        },
      ),
    )
  })
})
