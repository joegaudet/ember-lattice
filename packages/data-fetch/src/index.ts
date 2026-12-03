// A Lattice DataSource over `fetch` and the Lattice wire protocol (plan 5.5).
import type { DataSource, DataSourceCapabilities } from '@ember-lattice/data'
import type { RowsRequest, RowsResponse } from '@ember-lattice/protocol'

export interface FetchDataSourceOptions<Row> {
  url: string
  /** `POST` sends the request as the JSON body. `GET` sends it as JSON in the `q` query param. */
  method?: 'POST' | 'GET'
  headers?: HeadersInit
  getRowId(row: Row): string
  /** What the server does. Default: all of the protocol, with no transactions and no push. */
  capabilities?: Partial<DataSourceCapabilities>
  /** Default: the global `fetch`. */
  fetch?: typeof fetch
}

/** An HTTP error, or a body that is not a RowsResponse. The row model marks the block failed. */
export class FetchDataSourceError extends Error {
  readonly status: number
  readonly body: unknown

  constructor(message: string, status: number, body: unknown) {
    super(message)
    this.name = 'FetchDataSourceError'
    this.status = status
    this.body = body
  }
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  value instanceof Object && !Array.isArray(value)

/** The body is server data: check the shape before the grid reads it. */
function toResponse<Row>(body: unknown, status: number): RowsResponse<Row> {
  if (!isRecord(body) || !Array.isArray(body['rows'])) {
    throw new FetchDataSourceError('The response has no rows array.', status, body)
  }
  const count = body['count']
  if (count !== undefined && !Number.isSafeInteger(count)) {
    throw new FetchDataSourceError('The response count is not an integer.', status, body)
  }
  return body as unknown as RowsResponse<Row>
}

async function readBody(response: Response): Promise<unknown> {
  const text = await response.text()
  if (text === '') return null
  try {
    return JSON.parse(text)
  } catch {
    return text
  }
}

export function fetchDataSource<Row>(options: FetchDataSourceOptions<Row>): DataSource<Row> {
  const method = options.method ?? 'POST'
  return {
    capabilities: {
      sort: true,
      filter: true,
      group: true,
      aggregate: true,
      pivot: true,
      tree: false,
      count: true,
      transactions: false,
      push: false,
      ...options.capabilities,
    },
    getRowId: options.getRowId,
    async getRows(request: RowsRequest, signal: AbortSignal) {
      const doFetch = options.fetch ?? globalThis.fetch
      const headers = new Headers(options.headers)
      headers.set('accept', 'application/json')
      let url = options.url
      let body: string | undefined
      if (method === 'GET') {
        const query = `q=${encodeURIComponent(JSON.stringify(request))}`
        url += (url.includes('?') ? '&' : '?') + query
      } else {
        headers.set('content-type', 'application/json')
        body = JSON.stringify(request)
      }
      const response = await doFetch(url, { method, headers, signal, ...(body && { body }) })
      const data = await readBody(response)
      if (!response.ok) {
        throw new FetchDataSourceError(`HTTP ${response.status}`, response.status, data)
      }
      return toResponse<Row>(data, response.status)
    },
  }
}
