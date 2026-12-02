import { describe, expect, it } from 'vitest'
import type { AllowList, RowsRequest } from '@ember-lattice/protocol'
import { arrayDataSource } from '../src/array-source.ts'
import { loadAllRows } from '../src/client.ts'

const allow: AllowList = [{ name: 'id', type: 'number', key: true, sort: true }]
const rows = Array.from({ length: 25 }, (_, id) => ({ id }))

describe('loadAllRows', () => {
  it('pages through the source until it has every row', async () => {
    const inner = arrayDataSource(rows, allow)
    const seen: RowsRequest[] = []
    const source = {
      ...inner,
      getRows: (r: RowsRequest, s: AbortSignal) => (seen.push(r), inner.getRows(r, s)),
    }
    const all = await loadAllRows(source, { pageSize: 10 })
    expect(all.map(r => r.id)).toEqual(rows.map(r => r.id))
    expect(seen.map(r => r.range)).toEqual([
      { start: 0, end: 10 },
      { start: 10, end: 20 },
      { start: 20, end: 30 },
    ])
  })

  it('stops when the signal is aborted', async () => {
    const controller = new AbortController()
    controller.abort()
    await expect(
      loadAllRows(arrayDataSource(rows, allow), { signal: controller.signal }),
    ).rejects.toMatchObject({ name: 'AbortError' })
  })
})
