// The one data set of the guide: 48 orders. Every value comes from the index, so each example
// and its test see the same rows.
import type { AllowList } from '@ember-lattice/protocol'

export type Status = 'new' | 'packed' | 'shipped'

export type Order = {
  id: number
  customer: string
  region: 'North' | 'South' | 'East' | 'West'
  status: Status
  total: number
  items: number
  /** An ISO date, `2026-11-01` to `2026-11-28`. */
  date: string
  /** Sales of the last 7 days, for the sparkline examples. */
  trend: number[]
}

const CUSTOMERS = [
  'Ada Lovelace',
  'Grace Hopper',
  'Alan Turing',
  'Katherine Johnson',
  'Edsger Dijkstra',
  'Barbara Liskov',
  'Donald Knuth',
  'Margaret Hamilton',
]
const REGIONS = ['North', 'South', 'East', 'West'] as const
export const STATUSES: Status[] = ['new', 'packed', 'shipped']
export const STATUS_LABELS: Record<Status, string> = {
  new: 'New',
  packed: 'Packed',
  shipped: 'Shipped',
}

/** `count` orders. Order 1 is from Ada Lovelace in the North, with a total of 120. */
export function makeOrders(count = 48): Order[] {
  return Array.from({ length: count }, (_, index) => ({
    id: index + 1,
    customer: CUSTOMERS[index % CUSTOMERS.length]!,
    region: REGIONS[index % REGIONS.length]!,
    status: STATUSES[index % STATUSES.length]!,
    total: 120 + ((index * 37) % 400),
    items: 1 + (index % 5),
    date: `2026-11-${String(1 + (index % 28)).padStart(2, '0')}`,
    trend: Array.from({ length: 7 }, (_, day) => 2 + ((index + day * 3) % 9)),
  }))
}

/** The text of a total, as the examples show it: `$120`. */
export const money = (value: unknown) => `$${Number(value).toLocaleString('en-US')}`

/** The text of a status, as the examples show it: `New`. */
export const statusText = (value: unknown) => STATUS_LABELS[value as Status] ?? String(value)

/**
 * The allow-list of the orders, for the row model examples: the columns a request can sort,
 * filter, group and aggregate. A server uses the same list as its trust boundary.
 */
export const ORDER_ALLOW_LIST: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true, filter: ['eq'] },
  { name: 'customer', type: 'string', sort: true, filter: ['contains', 'eq'], search: true },
  { name: 'region', type: 'string', sort: true, group: true, filter: ['eq', 'in'] },
  { name: 'status', type: 'string', sort: true, group: true, filter: ['eq', 'in'] },
  { name: 'total', type: 'number', sort: true, filter: ['gt', 'lt'], aggregate: ['sum', 'avg'] },
  { name: 'items', type: 'number', sort: true, aggregate: ['sum'] },
]
