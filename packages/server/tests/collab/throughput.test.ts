// A measure, not a gate: LATTICE_PERF=1 prints how many submits each second the server
// sequences for one doc, with an IronCalc recalc in the same process for each submit.
import { describe, expect, it } from 'vitest'
import { createDocServer, createMemoryStore } from '../../src/index'
import type { CollabDoc } from '../../src/index'
import { newEngine } from '../../../formula-ironcalc/tests/load.ts'

function sheet(rows: number): CollabDoc {
  const ids = Array.from({ length: rows }, (_, i) => `r${i + 1}`)
  return {
    sheets: [
      {
        id: 's1',
        name: 'Sheet1',
        rows: ids,
        cols: ['c1', 'c2'],
        cells: ids.flatMap((r, i) => [
          { row: r, col: 'c1', value: i },
          { row: r, col: 'c2', formula: `={{c1,${r}}}*2+{{$c1,$r1}}` },
        ]),
      },
    ],
  }
}

describe.skipIf(process.env['LATTICE_PERF'] !== '1')('collab throughput', () => {
  it.each([50, 500, 5000])(
    'one doc with %i rows (2 cells each)',
    { timeout: 120_000 },
    async rows => {
      const server = createDocServer({ store: createMemoryStore(), engine: newEngine })
      await server.create('d1', sheet(rows))
      const conn = server.connect(() => {})
      await conn.receive({ v: 1, type: 'join', docId: 'd1', clientId: 'a', sinceSeq: 0 })
      const n = rows >= 5000 ? 100 : 500
      const t0 = performance.now()
      for (let i = 0; i < n; i++) {
        const op = { type: 'setCell', sheet: 's1', row: `r${(i % rows) + 1}`, col: 'c1', value: i }
        await conn.receive({
          v: 1,
          type: 'submit',
          docId: 'd1',
          clientId: 'a',
          opId: `o${i}`,
          baseSeq: i,
          ops: [op],
        })
      }
      const ms = performance.now() - t0
      console.log(
        `${rows * 2} cells: ${Math.round((n / ms) * 1000)} submits/s (${(ms / n).toFixed(2)} ms each)`,
      )
      expect((await server.snapshot('d1')).seq).toBe(n)
    },
  )
})
