import { describe, expect, it } from 'vitest'
import { LruMap } from '../src/lru.ts'

describe('LruMap', () => {
  it('evicts the least recently used entry above the limit', () => {
    const evicted: number[] = []
    const lru = new LruMap<number, string>(2, k => evicted.push(k))
    lru.set(1, 'a')
    lru.set(2, 'b')
    lru.touch(1)
    lru.set(3, 'c')
    lru.evict()
    expect([...lru.keys()]).toEqual([1, 3])
    expect(evicted).toEqual([2])
  })

  it('keeps pinned keys, also above the limit', () => {
    const lru = new LruMap<number, string>(1)
    lru.set(1, 'a')
    lru.set(2, 'b')
    lru.set(3, 'c')
    lru.evict(new Set([1, 2]))
    expect([...lru.keys()].sort()).toEqual([1, 2])
  })
})
