// Small caches for the getters of the grid. A getter that makes a value at its first read calls
// a method of one of these, so the getter writes nothing on the component.

/** A value that the first read makes. */
export class Once<T> {
  #made = false
  #value: T | undefined

  get(make: () => T): T {
    if (!this.#made) {
      this.#value = make()
      this.#made = true
    }
    return this.#value as T
  }
}

/** The same value while the key is the same: the memos of the table then hold. */
export class SameForKey<T> {
  #key: string | undefined
  #value: T | undefined

  get(key: string, value: T): T {
    if (key !== this.#key) {
      this.#key = key
      this.#value = value
    }
    return this.#value as T
  }
}

/**
 * The value that `make` gives for a key. A new key makes the value again. `release` gets the old
 * value when a new key replaces it, and at `clear`.
 */
export class ForRef<K, T> {
  #made = false
  #key: K | undefined
  #value: T | undefined
  #release: ((value: T) => void) | undefined

  constructor(release?: (value: T) => void) {
    this.#release = release
  }

  get(key: K, make: () => T): T {
    if (!this.#made || key !== this.#key) {
      if (this.#made) this.#release?.(this.#value as T)
      this.#key = key
      this.#value = make()
      this.#made = true
    }
    return this.#value as T
  }

  /** Releases the value, if there is one. The next `get` makes a new value. */
  clear(): void {
    if (this.#made) this.#release?.(this.#value as T)
    this.#made = false
    this.#key = undefined
    this.#value = undefined
  }
}

/**
 * The anchor elements of the `<:cell>` blocks, by key. The block content of a cell renders into
 * its anchor. An anchor has no box: the content is the content of the cell.
 */
export class Anchors {
  #anchors = new Map<string, HTMLElement>()

  get(key: string): HTMLElement {
    let anchor = this.#anchors.get(key)
    if (!anchor) {
      anchor = document.createElement('span')
      anchor.className = 'lt-cell-block'
      anchor.style.display = 'contents'
      this.#anchors.set(key, anchor)
    }
    return anchor
  }

  /** Keeps only the anchors of these keys. */
  keep(keys: ReadonlySet<string>): void {
    for (const key of this.#anchors.keys()) if (!keys.has(key)) this.#anchors.delete(key)
  }
}
