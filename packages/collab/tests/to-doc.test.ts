import { describe, expect, it } from 'vitest'
import { Workbook } from '@ember-lattice/sheet'
import type { CollabDoc } from '../src/index.ts'
import { toDoc } from '../src/index.ts'
import { nullEngine } from './harness.ts'

describe('toDoc', () => {
  it('gives the doc of a workbook, so a new server can start from it', async () => {
    const doc: CollabDoc = {
      styles: { head: { bold: true } },
      sheets: [
        {
          id: 's1',
          name: 'Budget',
          rows: ['r1', 'r2'],
          cols: ['c1', 'c2'],
          cells: [
            { row: 'r1', col: 'c1', value: 'Item', style: 'head' },
            { row: 'r2', col: 'c1', value: 4 },
            { row: 'r2', col: 'c2', formula: '={{c1,r2}}*2' },
          ],
          frozen: { rows: 1, cols: 0 },
        },
      ],
    }
    const book = new Workbook(nullEngine())
    await book.load(doc)
    const out = toDoc(book)
    expect(out.sheets[0]).toMatchObject({ id: 's1', name: 'Budget', rows: ['r1', 'r2'] })
    expect(out.sheets[0]!.frozen).toEqual({ rows: 1, cols: 0 })
    expect(out.sheets[0]!.cells).toEqual(
      expect.arrayContaining([
        expect.objectContaining({ row: 'r1', col: 'c1', value: 'Item', style: 'head' }),
        expect.objectContaining({ row: 'r2', col: 'c2', formula: '={{c1,r2}}*2' }),
      ]),
    )
    expect(out.styles).toEqual({ head: { bold: true } })
  })
})
