import { describe, expect, it } from 'vitest'
import { copyRefusal, DEFAULT_COPY_LIMIT } from '../src/grid/copy-plan.ts'

const range = (r1: number, r2: number, c1: number, c2: number) => ({
  minRowIndex: r1,
  maxRowIndex: r2,
  minColumnIndex: c1,
  maxColumnIndex: c2,
})

describe('copyRefusal (ADR 0028)', () => {
  const base = { limit: DEFAULT_COPY_LIMIT, refuseManyRanges: false }

  it('allows a copy of loaded rows', () => {
    expect(copyRefusal({ ...base, ranges: [range(0, 9, 0, 2)] })).toBeNull()
  })

  it('has a default limit of 100,000 cells', () => {
    expect(DEFAULT_COPY_LIMIT).toBe(100_000)
    expect(copyRefusal({ ...base, ranges: [range(0, 49_999, 0, 1)] })).toBeNull()
    expect(copyRefusal({ ...base, ranges: [range(0, 50_000, 0, 1)] })).toBe('tooLarge')
  })

  it('counts the cells of all ranges for the limit', () => {
    const ranges = [range(0, 1, 0, 1), range(5, 5, 0, 0)]
    expect(copyRefusal({ ...base, limit: 5, ranges })).toBeNull()
    expect(copyRefusal({ ...base, limit: 4, ranges })).toBe('tooLarge')
  })

  it('refuses many ranges only when they share no rows and no columns, and only on opt-in', () => {
    const apart = [range(0, 1, 0, 0), range(3, 3, 2, 2)]
    expect(copyRefusal({ ...base, ranges: apart })).toBeNull()
    expect(copyRefusal({ ...base, refuseManyRanges: true, ranges: apart })).toBe('manyRanges')
    const sameRows = [range(0, 1, 0, 0), range(0, 1, 3, 4)]
    expect(copyRefusal({ ...base, refuseManyRanges: true, ranges: sameRows })).toBeNull()
    const sameColumns = [range(0, 1, 2, 3), range(5, 9, 2, 3)]
    expect(copyRefusal({ ...base, refuseManyRanges: true, ranges: sameColumns })).toBeNull()
  })

  it('checks in the order manyRanges, tooLarge, failed, notLoaded', () => {
    const isLoaded = () => false
    const isFailed = () => true
    const ranges = [range(0, 3, 0, 0), range(5, 6, 2, 2)]
    const all = { ranges, isLoaded, isFailed, limit: 1, refuseManyRanges: true }
    expect(copyRefusal(all)).toBe('manyRanges')
    expect(copyRefusal({ ...all, refuseManyRanges: false })).toBe('tooLarge')
    expect(copyRefusal({ ...all, refuseManyRanges: false, limit: 100 })).toBe('failed')
    expect(
      copyRefusal({ ...all, refuseManyRanges: false, limit: 100, isFailed: () => false }),
    ).toBe('notLoaded')
  })

  it('reads each row one time, and no row when the size is over the limit', () => {
    const read: number[] = []
    const isLoaded = (i: number) => {
      read.push(i)
      return true
    }
    copyRefusal({ ...base, isLoaded, ranges: [range(0, 2, 0, 0), range(1, 3, 2, 2)] })
    expect(read).toEqual([0, 1, 2, 3])
    read.length = 0
    copyRefusal({ ...base, limit: 1, isLoaded, ranges: [range(0, 2, 0, 0)] })
    expect(read).toEqual([])
  })
})
