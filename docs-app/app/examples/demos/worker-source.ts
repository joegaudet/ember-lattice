// A `DataSource` over the demo server in a worker (ADR 0025). To the row models it is the same
// as `fetchDataSource` over HTTP: each request is a message, and an abort is a `cancel`.
import { waitForPromise } from '@ember/test-waiters'
import {
  ProtocolValidationError,
  type AllowList,
  type MutateResult,
  type RowOp,
  type Transaction,
} from '@ember-lattice/protocol'
import type { DataSource } from '@ember-lattice/data'
import type { DatasetName, InitMessage } from './datasets.ts'
import type { ClientMessage, ServerMessage } from '../../../workers/row-server.ts'

export interface WorkerSource<T> extends DataSource<T> {
  /** Ends when the worker made its rows. */
  readonly ready: Promise<Extract<ServerMessage, { type: 'ready' }>>
  /** Starts or stops the live updates of the server. */
  ticks(on: boolean): void
  /** Stops the worker. */
  terminate(): void
}

interface Waiting {
  resolve: (message: ServerMessage) => void
  reject: (error: unknown) => void
}

const abortError = () => new DOMException('The request was aborted.', 'AbortError')

export function workerSource<T extends object>(
  dataset: DatasetName,
  count: number,
  allowList: AllowList,
): WorkerSource<T> {
  const worker = new Worker(new URL('../../../workers/row-server.worker.ts', import.meta.url), {
    type: 'module',
  })
  const key = allowList.find(c => c.key === true)!.name
  const waiting = new Map<number, Waiting>()
  const listeners = new Set<(tx: Transaction<T>) => void>()
  let nextId = 0
  type Ready = Extract<ServerMessage, { type: 'ready' }>
  let readyFn: (m: Ready) => void = () => {}
  let stopFn: (error: unknown) => void = () => {}
  const ready = waitForPromise(
    new Promise<Ready>((resolve, reject) => {
      readyFn = resolve
      stopFn = reject
    }),
  )
  // A page that goes away before the worker is ready must not fail on that.
  ready.catch(() => {})

  const post = (message: InitMessage | ClientMessage) => worker.postMessage(message)

  worker.addEventListener('message', (event: MessageEvent<ServerMessage>) => {
    const m = event.data
    if (m.type === 'ready') return readyFn(m)
    if (m.type === 'tx') {
      // The worker rows are plain objects, as `T` is.
      for (const listener of listeners) listener(m.tx as unknown as Transaction<T>)
      return
    }
    const wait = waiting.get(m.id)
    waiting.delete(m.id)
    if (m.type === 'error') wait?.reject(new ProtocolValidationError(m.issues))
    else wait?.resolve(m)
  })
  post({ type: 'init', dataset, count })

  /** One request and its answer. A test waits for it; it never waits for a tick. */
  function call(message: ClientMessage & { id: number }, signal?: AbortSignal) {
    return waitForPromise(
      new Promise<ServerMessage>((resolve, reject) => {
        if (signal?.aborted) return reject(abortError())
        waiting.set(message.id, { resolve, reject })
        signal?.addEventListener('abort', () => {
          waiting.delete(message.id)
          post({ type: 'cancel', id: message.id })
          reject(abortError())
        })
        post(message)
      }),
    )
  }

  const source: WorkerSource<T> = {
    capabilities: {
      sort: true,
      filter: true,
      group: true,
      aggregate: true,
      pivot: true,
      tree: false,
      count: true,
      transactions: true,
      push: true,
    },
    ready,
    getRowId: row => String(Reflect.get(row, key)),
    async getRows(request, signal) {
      const m = await call({ type: 'rows', id: ++nextId, request }, signal)
      if (m.type !== 'rows') throw new Error(`unexpected answer: ${m.type}`)
      return { ...m.response, rows: m.response.rows as unknown as T[] }
    },
    async mutate(ops) {
      const m = await call({ type: 'mutate', id: ++nextId, ops: ops as unknown as RowOp[] })
      if (m.type !== 'mutate') throw new Error(`unexpected answer: ${m.type}`)
      return m.result as unknown as MutateResult<T>
    },
    subscribe(onChange) {
      listeners.add(onChange)
      return () => listeners.delete(onChange)
    },
    ticks: on => post({ type: 'ticks', on }),
    terminate: () => {
      worker.terminate()
      stopFn(abortError())
      for (const wait of waiting.values()) wait.reject(abortError())
      waiting.clear()
    },
  }
  return source
}
