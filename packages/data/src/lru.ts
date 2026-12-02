/**
 * A map that keeps its entries in use order. `evict` removes the oldest entries above the limit;
 * the caller calls it after it marks the keys in use.
 */
export class LruMap<K, V> {
  private map = new Map<K, V>()

  readonly max: number
  private onEvict: ((key: K, value: V) => void) | undefined

  constructor(max: number, onEvict?: (key: K, value: V) => void) {
    this.max = max
    this.onEvict = onEvict
  }

  get size() {
    return this.map.size
  }

  get(key: K): V | undefined {
    return this.map.get(key)
  }

  has(key: K) {
    return this.map.has(key)
  }

  keys() {
    return this.map.keys()
  }

  values() {
    return this.map.values()
  }

  /** Make the entry the most recently used. */
  touch(key: K) {
    const value = this.map.get(key)
    if (value === undefined) return
    this.map.delete(key)
    this.map.set(key, value)
  }

  set(key: K, value: V) {
    this.map.delete(key)
    this.map.set(key, value)
  }

  delete(key: K) {
    const value = this.map.get(key)
    if (value === undefined) return
    this.map.delete(key)
    this.onEvict?.(key, value)
  }

  clear() {
    for (const key of [...this.map.keys()]) this.delete(key)
  }

  /** Evict the oldest entries above the limit. Pinned keys stay, also above the limit. */
  evict(pinned: ReadonlySet<K> = new Set()) {
    for (const key of [...this.map.keys()]) {
      if (this.map.size <= this.max) return
      if (!pinned.has(key)) this.delete(key)
    }
  }
}
