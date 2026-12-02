import { describe, expect, it } from 'vitest'
import { TransactionBatcher } from '../src/batch.ts'

describe('TransactionBatcher', () => {
  it('applies all the transactions of one frame in one call', async () => {
    const frames: Array<() => void> = []
    const applied: number[][] = []
    const batcher = new TransactionBatcher<number>(
      list => applied.push(list),
      cb => frames.push(cb),
    )
    const a = batcher.add(1)
    const b = batcher.add(2)
    expect(frames).toHaveLength(1)
    expect(applied).toEqual([])
    frames[0]!()
    await Promise.all([a, b])
    expect(applied).toEqual([[1, 2]])
    batcher.add(3)
    expect(frames).toHaveLength(2)
  })
})
