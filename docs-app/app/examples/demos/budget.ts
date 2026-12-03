// The first state of the shared sheet: a small budget with formulas. A reference is
// `{{column,row}}` by ID, so it stays correct when rows and columns move.
import type { CollabDoc } from '@ember-lattice/collab'

const ids = (prefix: string, n: number) => Array.from({ length: n }, (_, i) => `${prefix}${i + 1}`)

const ITEMS: [string, number, number][] = [
  ['Laptops', 1450, 4],
  ['Monitors', 320, 6],
  ['Desks', 410, 4],
  ['Chairs', 280, 8],
  ['Licences', 96, 12],
]

export function budget(): CollabDoc {
  const last = `r${ITEMS.length + 1}`
  return {
    styles: { head: { bold: true } },
    sheets: [
      {
        id: 's1',
        name: 'Budget',
        rows: ids('r', 40),
        cols: ids('c', 6),
        cells: [
          { row: 'r1', col: 'c1', value: 'Item', style: 'head' },
          { row: 'r1', col: 'c2', value: 'Cost', style: 'head' },
          { row: 'r1', col: 'c3', value: 'Count', style: 'head' },
          { row: 'r1', col: 'c4', value: 'Total', style: 'head' },
          ...ITEMS.flatMap(([item, cost, count], i) => {
            const r = `r${i + 2}`
            return [
              { row: r, col: 'c1', value: item },
              { row: r, col: 'c2', value: cost, format: '#,##0.00' },
              { row: r, col: 'c3', value: count },
              { row: r, col: 'c4', formula: `={{c2,${r}}}*{{c3,${r}}}`, format: '#,##0.00' },
            ]
          }),
          { row: 'r8', col: 'c3', value: 'Sum', style: 'head' },
          { row: 'r8', col: 'c4', formula: `=SUM({{c4,r2:c4,${last}}})`, format: '#,##0.00' },
        ],
      },
    ],
  }
}
