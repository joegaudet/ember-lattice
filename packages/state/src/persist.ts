import is from '@sindresorhus/is'
import { applyGridState, gridState } from './grid-state.ts'
import type { GridState, GridStateHost, TableLike } from './grid-state.ts'
import { consoleWarn, sameJson } from './internal.ts'
import type { StateStore } from './stores.ts'

export interface StateLayers {
  url?: GridState
  personal?: GridState
  shared?: GridState
  /** The column defaults: the state of the grid before any store loads. */
  defaults: GridState
}

/**
 * The state to show. The first layer that is there wins as a whole: URL, then the personal
 * view, then the shared view. Its missing keys come from the defaults, never from a lower
 * layer, so a shared link shows the same grid to each person.
 */
export function resolveState({ url, personal, shared, defaults }: StateLayers): GridState {
  return { ...defaults, ...(url ?? personal ?? shared) }
}

/** The keys of `state` that differ from `defaults`. A store keeps only these. */
export function withoutDefaults(state: GridState, defaults: GridState): GridState {
  const record = defaults as unknown as Record<string, unknown>
  return Object.fromEntries(
    Object.entries(state).filter(
      ([key, value]) => key === 'v' || !(key in record) || !sameJson(value, record[key]),
    ),
  ) as unknown as GridState
}

export interface PersistOptions {
  /** The name of this grid's state in each store (the query param, for the URL store). */
  key: string
  /** The stores, highest precedence first: for example URL, localStorage, server. */
  stores: StateStore[]
  /** The Grid, for its own keys (scroll offset and active cell). */
  host?: GridStateHost
  /** The milliseconds to wait after the last change before a save. The default is 300. */
  wait?: number
  warn?: (message: string) => void
}

export interface Persistence {
  /** Resolves when the load is done, also when an async store gave the state. */
  ready: Promise<void>
  /** Saves a pending change now. */
  flush(): Promise<void>
  /** Stops all saves and subscriptions. Call it when the grid goes away. */
  stop(): void
}

type Loaded = GridState | undefined

/**
 * Loads the state of `table` from the first store that has one, and saves each change to all
 * stores after a debounce. Call it before the grid renders: a sync store (URL, localStorage)
 * then applies before the first read of the table, and an async store applies when it
 * resolves. No save runs during a render, because each save waits for a timer.
 */
export function persistGridState(table: TableLike, options: PersistOptions): Persistence {
  const { key, stores, host, wait = 300, warn = consoleWarn } = options
  const defaults = gridState(table, host)
  const current = () => withoutDefaults(gridState(table, host), defaults)
  let last = current()
  let timer: ReturnType<typeof setTimeout> | undefined
  let stopped = false

  const apply = (state: Loaded) => {
    if (stopped) return
    applyGridState(table, resolveState({ url: state, defaults }), host)
    last = current()
  }

  const loadFrom = (index: number): Loaded | Promise<Loaded> => {
    const store = stores[index]
    if (!store) return undefined
    let result: Loaded | Promise<Loaded>
    try {
      result = store.load(key)
    } catch (error) {
      warn(`Lattice state: a store did not load "${key}". ${String(error)}`)
      return loadFrom(index + 1)
    }
    if (!is.promise(result)) return result ?? loadFrom(index + 1)
    return result.then(
      state => state ?? loadFrom(index + 1),
      (error: unknown) => {
        warn(`Lattice state: a store did not load "${key}". ${String(error)}`)
        return loadFrom(index + 1)
      },
    )
  }

  const save = async () => {
    timer = undefined
    const state = current()
    if (stopped || sameJson(state, last)) return
    last = state
    await Promise.all(
      stores.map(store =>
        Promise.resolve()
          .then(() => store.save(key, state))
          .catch((error: unknown) => {
            warn(`Lattice state: a store did not save "${key}". ${String(error)}`)
          }),
      ),
    )
  }

  const schedule = () => {
    if (stopped) return
    clearTimeout(timer)
    timer = setTimeout(() => void save(), wait)
  }

  const loaded = loadFrom(0)
  let ready: Promise<void>
  if (is.promise(loaded)) {
    const before = current()
    ready = loaded.then(state => {
      // A change by the user while the store loaded wins over the stored state.
      if (state && sameJson(current(), before)) apply(state)
    })
  } else {
    if (loaded) apply(loaded)
    ready = Promise.resolve()
  }

  const subscriptions = [
    table.store.subscribe(schedule).unsubscribe,
    host?.subscribe?.(schedule),
    // A store also tells about its own save (the router fires `routeDidChange` later). That
    // echo is skipped, so it cannot undo a change that the user made after the save.
    ...stores.map(store =>
      store.subscribe?.(key, state => {
        if (!sameJson(withoutDefaults(resolveState({ url: state, defaults }), defaults), last)) {
          apply(state)
        }
      }),
    ),
  ]

  return {
    ready,
    flush() {
      clearTimeout(timer)
      return save()
    },
    stop() {
      stopped = true
      clearTimeout(timer)
      for (const unsubscribe of subscriptions) unsubscribe?.()
    },
  }
}
