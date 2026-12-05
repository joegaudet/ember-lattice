// Data sources and the features of a server grid, for the row model tests and the demos.
import {
  columnFilteringFeature,
  columnGroupingFeature,
  columnSizingFeature,
  emberReactivityBindings,
  globalFilteringFeature,
  rowSortingFeature,
  tableFeatures,
} from '@ember-lattice/core'
import type { Table } from '@ember-lattice/core'
import { arrayDataSource } from '@ember-lattice/data'
import type { DataSource } from '@ember-lattice/data'
import type { AllowList, RowsRequest, RowsResponse } from '@ember-lattice/protocol'

export interface Person {
  id: number
  name: string
  team: string
  salary: number
}

export const TEAMS = ['red', 'green', 'blue']

export const peopleAllowList: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true, filter: ['eq'] },
  { name: 'name', type: 'string', sort: true, filter: ['contains', 'eq'], search: true },
  { name: 'team', type: 'string', sort: true, group: true, filter: ['eq', 'in'] },
  { name: 'salary', type: 'number', sort: true, filter: ['gt', 'lt'], aggregate: ['sum', 'avg'] },
]

export const people = (count: number): Person[] =>
  Array.from({ length: count }, (_, i) => ({
    id: i,
    name: `Person ${i}`,
    team: TEAMS[i % TEAMS.length]!,
    salary: 1000 + i,
  }))

export const serverFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnFilteringFeature,
  columnGroupingFeature,
  columnSizingFeature,
  globalFilteringFeature,
  rowSortingFeature,
})

/** The table of a server grid with `<PersonColumns>`: the server sorts, filters and groups. */
export type ServerTable = Table<typeof serverFeatures, Person>

/**
 * A `@rowModel` function that keeps the model that the grid makes, for a test that reads the
 * model or calls it. Give it a `forGrid` function of `@ember-lattice/data`, and give
 * `rowModel` to the grid.
 */
export class KeptModel<Model> {
  private readonly make: (table: object) => Model
  private made: Model | undefined

  constructor(make: (table: object) => Model) {
    this.make = make
  }

  /** The function for `@rowModel`. */
  rowModel = (table: object): Model => (this.made = this.make(table))

  /** The model that the grid made. It throws before the grid renders. */
  get model(): Model {
    if (this.made === undefined) throw new Error('the grid has not made the row model')
    return this.made
  }
}

interface Pending {
  request: RowsRequest
  signal: AbortSignal
  resolve(): void
  reject(error: unknown): void
}

/**
 * A source that holds each request until the test resolves it, and counts the aborted ones.
 * With `auto`, it answers at once.
 */
export class ControlledSource<Row> implements DataSource<Row> {
  readonly inner: DataSource<Row>
  pending: Pending[] = []
  requests: RowsRequest[] = []
  aborted = 0
  auto = false
  /** The next N requests fail. */
  failures = 0

  constructor(inner: DataSource<Row>) {
    this.inner = inner
  }

  get capabilities() {
    return this.inner.capabilities
  }

  getRowId(row: Row) {
    return this.inner.getRowId(row)
  }

  subscribe(onChange: Parameters<NonNullable<DataSource<Row>['subscribe']>>[0]) {
    return this.inner.subscribe?.(onChange) ?? (() => {})
  }

  getRows(request: RowsRequest, signal: AbortSignal): Promise<RowsResponse<Row>> {
    this.requests.push(request)
    signal.addEventListener('abort', () => this.aborted++)
    if (this.failures > 0) {
      this.failures--
      return Promise.reject(new Error('HTTP 500'))
    }
    if (this.auto) return this.inner.getRows(request, signal)
    return new Promise((resolve, reject) => {
      this.pending.push({
        request,
        signal,
        resolve: () => void this.inner.getRows(request, signal).then(resolve, reject),
        reject,
      })
    })
  }

  /** Answer every held request. */
  resolveAll() {
    const list = this.pending
    this.pending = []
    for (const p of list) p.resolve()
  }
}

export const peopleSource = (count: number) =>
  new ControlledSource(arrayDataSource(people(count), peopleAllowList))
