// The demo server (ADR 0025). It runs in a Web Worker, so the guide needs no hosted server. Each
// request goes through the real protocol code: `parseRowsRequest` checks it against the
// allow-list, and `evaluate` (the reference implementation) answers it. A floor on the time of
// each answer makes the latency of a real network.
import {
  evaluate,
  LIMITS,
  parseRowsRequest,
  ProtocolValidationError,
  type AllowList,
  type GroupKey,
  type MutateResult,
  type ProtocolIssue,
  type Row,
  type RowOp,
  type RowsRequest,
  type RowsResponse,
  type Transaction,
} from '@ember-lattice/protocol'

/** A message from the page to the server. */
export type ClientMessage =
  | { type: 'rows'; id: number; request: RowsRequest }
  | { type: 'cancel'; id: number }
  | { type: 'mutate'; id: number; ops: RowOp<Row>[] }
  | { type: 'ticks'; on: boolean }

/** A message from the server to the page. */
export type ServerMessage =
  | { type: 'ready'; count: number; ms: number; anchor?: string }
  | { type: 'rows'; id: number; response: RowsResponse; ms: number }
  | { type: 'mutate'; id: number; result: MutateResult<Row> }
  | { type: 'error'; id: number; message: string; issues: ProtocolIssue[] }
  | { type: 'tx'; tx: Transaction<Row> }

export interface RowServerOptions {
  rows: Row[]
  allowList: AllowList
  /**
   * An index on these columns, as a database has one. A request whose `group.by` starts with
   * these columns gets only the rows of its group keys, not every row.
   */
  index?: string[]
  /** The least time of an answer in ms: the network. Default: 40 to 120 ms. */
  latency?: () => number
  /** Requests that the server answers before it says that it is ready. */
  warm?: RowsRequest[]
  /** Changes a few rows at each tick. The server sends them as live updates. */
  tick?: (rows: Row[]) => Row[]
  /** The time between ticks in ms. Default 400. */
  tickEvery?: number
  /** A cursor that the server gives the page, so a list can start in the middle. */
  anchor?: string
}

type Send = (message: ServerMessage) => void

const defaultLatency = () => 40 + Math.random() * 80

/**
 * Makes the server. `send` takes each answer; the return value takes each request. A request
 * waits in a queue, so a `cancel` drops it before it runs, as an aborted HTTP request does.
 */
export function createRowServer(options: RowServerOptions, send: Send) {
  const { rows, allowList, index = [], latency = defaultLatency } = options
  const key = allowList.find(c => c.key === true)!.name
  const byId = new Map(rows.map(row => [String(row[key]), row]))

  // The index: the rows of each group key prefix, `[]`, `["North"]`, `["North","Desk 1"]`.
  const groups = new Map<string, Row[]>([['[]', rows]])
  for (const row of rows) {
    for (let depth = 1; depth <= index.length; depth++) {
      const id = JSON.stringify(index.slice(0, depth).map(c => row[c] ?? null))
      let list = groups.get(id)
      if (!list) groups.set(id, (list = []))
      list.push(row)
    }
  }

  /** The rows that can match the request: one group of the index, or all rows. */
  function scope(request: RowsRequest): Row[] {
    const { by, keys } = request.group
    let depth = 0
    while (depth < keys.length && depth < index.length && by[depth] === index[depth]) depth++
    return groups.get(JSON.stringify(keys.slice(0, depth))) ?? []
  }

  // shortcut: a group level is computed once and kept, because no request groups or aggregates
  // the ticking columns. Clear the cache on each change when a demo ticks such a column.
  const levels = new Map<string, RowsResponse>()

  function answer(request: RowsRequest): RowsResponse {
    const parsed = parseRowsRequest(request, allowList)
    if (!parsed.ok) throw new ProtocolValidationError(parsed.errors)
    const req = parsed.value
    const { range } = req
    // A leaf block, or a cursor page: `evaluate` over the rows of its group.
    if (req.group.keys.length >= req.group.by.length || !('start' in range)) {
      return evaluate(req, scope(req), allowList)
    }
    const cacheKey = JSON.stringify({ ...req, range: null, count: null })
    let level = levels.get(cacheKey)
    if (!level) {
      level = evaluate({ ...req, range: { start: 0, end: LIMITS.maxPage } }, scope(req), allowList)
      levels.set(cacheKey, level)
    }
    const all = level.rows
    const from = Math.min(range.start, all.length)
    const to = Math.min(range.end, all.length)
    const out: RowsResponse = { ...level, rows: all.slice(from, to) }
    if (!(req.count === true || to >= all.length)) delete out.count
    return out
  }

  const queue: Extract<ClientMessage, { type: 'rows' }>[] = []
  let running = false

  function next() {
    const message = queue.shift()
    if (!message) {
      running = false
      return
    }
    const start = performance.now()
    try {
      const response = answer(message.request)
      remember(message.request, response)
      const ms = performance.now() - start
      setTimeout(() => send({ type: 'rows', id: message.id, response, ms }), latency() - ms)
    } catch (error) {
      const issues = (error as { errors?: ProtocolIssue[] }).errors ?? []
      send({ type: 'error', id: message.id, message: String(error), issues })
    }
    // A new task for each request, so a cancel can come in between.
    setTimeout(next, 0)
  }

  // The leaf rows that the page got last, with the group keys of their level: the rows in view.
  const served = new Map<string, GroupKey[]>()
  function remember(request: RowsRequest, response: RowsResponse) {
    if (request.group.keys.length < request.group.by.length || request.pivot) return
    for (const row of response.rows) {
      const id = String(row[key])
      served.delete(id)
      served.set(id, request.group.keys)
    }
    for (const id of served.keys()) {
      if (served.size <= 500) break
      served.delete(id)
    }
  }

  let timer: ReturnType<typeof setInterval> | undefined
  function ticks(on: boolean) {
    clearInterval(timer)
    const { tick } = options
    if (!on || !tick) return
    timer = setInterval(() => {
      const ids = [...served.keys()]
      const picked = ids.length ? tick(ids.map(id => byId.get(id)!)) : []
      // One transaction for each group: a server row model finds the rows by their group keys.
      const routes = new Map<string, Transaction<Row>>()
      for (const row of picked) {
        const route = served.get(String(row[key])) ?? []
        const id = JSON.stringify(route)
        let tx = routes.get(id)
        if (!tx) routes.set(id, (tx = { v: 1, route, update: [] }))
        tx.update!.push({ ...row })
      }
      for (const tx of routes.values()) send({ type: 'tx', tx })
    }, options.tickEvery ?? 400)
  }

  function mutate(id: number, ops: RowOp<Row>[]) {
    const tx: Transaction<Row> = { v: 1 }
    const results = ops.map(op => {
      if (op.type !== 'update') {
        return { status: 'error' as const, id: 'id' in op ? op.id : '', message: 'read only' }
      }
      const row = byId.get(op.id)
      if (!row) return { status: 'error' as const, id: op.id, message: `no row ${op.id}` }
      Object.assign(row, op.changes)
      ;(tx.update ??= []).push({ ...row })
      return { status: 'ok' as const, id: op.id, row: { ...row } }
    })
    levels.clear()
    setTimeout(() => send({ type: 'mutate', id, result: { results, transaction: tx } }), latency())
  }

  // Warm the cache, then say that the server is ready.
  const start = performance.now()
  for (const request of options.warm ?? []) answer(request)
  const ms = performance.now() - start
  send({ type: 'ready', count: rows.length, ms, ...(options.anchor && { anchor: options.anchor }) })

  return (message: ClientMessage) => {
    switch (message.type) {
      case 'rows':
        queue.push(message)
        if (!running) {
          running = true
          setTimeout(next, 0)
        }
        return
      case 'cancel': {
        const at = queue.findIndex(m => m.id === message.id)
        if (at >= 0) queue.splice(at, 1)
        return
      }
      case 'mutate':
        return mutate(message.id, message.ops)
      case 'ticks':
        return ticks(message.on)
    }
  }
}
