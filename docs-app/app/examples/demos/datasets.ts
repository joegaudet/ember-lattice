// The data of the demos. The worker makes the rows, so the page thread never holds them. Every
// value comes from the index, so a test sees the same rows each time.
import type { AllowList, Row, RowsRequest } from '@ember-lattice/protocol'
import type { RowServerOptions } from '../../../workers/row-server.ts'

/** The first message to the worker: the data set to serve, and its row count. */
export interface InitMessage {
  type: 'init'
  dataset: DatasetName
  count: number
}

const REGIONS = ['North', 'South', 'East', 'West']
const SYMBOLS = ['ACME', 'BOLT', 'CRUX', 'DYNE', 'EPIC', 'FLUX', 'GRIT', 'HALO']
const DESKS = 12

/** The trades of the 1M-row demo. `price` and `change` tick; nothing groups or sums them. */
export const TRADE_ALLOW_LIST: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true },
  { name: 'region', type: 'string', sort: true, group: true, filter: ['eq', 'in'] },
  { name: 'desk', type: 'string', sort: true, group: true, filter: ['eq', 'in'] },
  { name: 'symbol', type: 'string', sort: true, group: true, filter: ['eq', 'in'], search: true },
  { name: 'side', type: 'string', sort: true, group: true },
  { name: 'qty', type: 'number', sort: true, aggregate: ['sum', 'avg'] },
  { name: 'price', type: 'number', sort: true },
  { name: 'change', type: 'number', sort: true },
]

/** The group columns and the sums of the trades grid. The page and the worker share them. */
export const TRADE_GROUP_BY = ['region', 'desk']
export const TRADE_AGGREGATE = [{ column: 'qty', fn: 'sum' }] as const
export const TRADE_PIVOT = {
  by: ['side'],
  values: [{ column: 'qty', fn: 'sum' }],
} satisfies RowsRequest['pivot']

export interface Trade {
  id: number
  region: string
  desk: string
  symbol: string
  side: 'Buy' | 'Sell'
  qty: number
  price: number
  change: number
}

export function makeTrades(count: number): Trade[] {
  const trades = new Array<Trade>(count)
  for (let i = 0; i < count; i++) {
    const price = 20 + ((i * 7919) % 18000) / 100
    trades[i] = {
      id: i + 1,
      region: REGIONS[i % REGIONS.length]!,
      desk: `Desk ${1 + ((i >> 2) % DESKS)}`,
      symbol: SYMBOLS[(i * 5) % SYMBOLS.length]!,
      side: i % 3 === 0 ? 'Sell' : 'Buy',
      qty: 100 * (1 + (i % 50)),
      price,
      change: 0,
    }
  }
  return trades
}

/** A move of a few cents on a few rows, as a market feed sends. */
function tickTrades(rows: Row[]): Row[] {
  const picked = Array.from({ length: 4 }, () => rows[Math.floor(Math.random() * rows.length)]!)
  for (const row of picked) {
    const move = Math.round((Math.random() - 0.5) * 200) / 100
    row['price'] = Math.max(1, Math.round(((row['price'] as number) + move) * 100) / 100)
    row['change'] = Math.round(((row['change'] as number) + move) * 100) / 100
  }
  return [...new Set(picked)]
}

/**
 * The root group level, with and without the pivot: the server computes these at start. They
 * are the requests of the grid: `ServerRowModel` names each aggregate value by its column.
 */
function tradeWarm(): RowsRequest[] {
  const base: RowsRequest = {
    v: 1,
    range: { start: 0, end: 100 },
    sort: [],
    filter: null,
    group: { by: TRADE_GROUP_BY, keys: [] },
    aggregate: TRADE_AGGREGATE.map(a => ({ ...a, as: a.column })),
  }
  return [base, { ...base, pivot: TRADE_PIVOT }]
}

/** The posts of the feed demo: the newest post has the highest ID. */
export const POST_ALLOW_LIST: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true },
  { name: 'author', type: 'string', sort: true },
  { name: 'text', type: 'string' },
  { name: 'likes', type: 'number', sort: true },
]

export interface Post {
  id: number
  author: string
  text: string
  likes: number
}

const AUTHORS = ['Ada', 'Grace', 'Alan', 'Katherine', 'Edsger', 'Barbara', 'Donald', 'Margaret']
const TOPICS = ['a new index', 'the release notes', 'a flaky test', 'the pivot', 'a cold cache']

export function makePosts(count: number): Post[] {
  return Array.from({ length: count }, (_, i) => ({
    id: i + 1,
    author: AUTHORS[i % AUTHORS.length]!,
    text: `Post ${i + 1}: a note about ${TOPICS[i % TOPICS.length]}.`,
    likes: (i * 37) % 120,
  }))
}

/** The tasks of the kanban demo. */
export const TASK_ALLOW_LIST: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true },
  { name: 'title', type: 'string', sort: true },
  { name: 'status', type: 'string', sort: true, group: true, filter: ['eq', 'in'] },
  { name: 'owner', type: 'string', sort: true },
]

export type TaskStatus = 'todo' | 'doing' | 'done'

export interface Task {
  id: number
  title: string
  status: TaskStatus
  owner: string
}

const TASKS = ['Write the ADR', 'Fix the scroll', 'Port a test', 'Review the PR', 'Ship 0.1']

export function makeTasks(count: number): Task[] {
  const statuses: TaskStatus[] = ['todo', 'doing', 'done']
  return Array.from({ length: count }, (_, i) => ({
    id: i + 1,
    title: `${TASKS[i % TASKS.length]} (${i + 1})`,
    status: statuses[i % 3]!,
    owner: AUTHORS[i % AUTHORS.length]!,
  }))
}

export const DATASETS = {
  trades: (count: number): RowServerOptions => ({
    rows: makeTrades(count) as unknown as Row[],
    allowList: TRADE_ALLOW_LIST,
    index: TRADE_GROUP_BY,
    warm: tradeWarm(),
    tick: tickTrades,
  }),
  posts: (count: number): RowServerOptions => ({
    rows: makePosts(count) as unknown as Row[],
    allowList: POST_ALLOW_LIST,
    // The reference cursor is the sort values of a row: `id` down, then the key. The feed asks
    // for the posts after the middle one, so it starts in the middle and loads in both ways.
    anchor: JSON.stringify([Math.ceil(count / 2) + 1, Math.ceil(count / 2) + 1]),
  }),
  tasks: (count: number): RowServerOptions => ({
    rows: makeTasks(count) as unknown as Row[],
    allowList: TASK_ALLOW_LIST,
  }),
}

export type DatasetName = keyof typeof DATASETS
