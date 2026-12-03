import { describe, expect, it } from 'vitest'
import type { RowsRequest } from '@ember-lattice/protocol'
import { FetchDataSourceError, fetchDataSource } from '../src/index.ts'

const request: RowsRequest = {
  v: 1,
  range: { start: 0, end: 2 },
  sort: [{ column: 'id', dir: 'asc' }],
  filter: null,
  group: { by: [], keys: [] },
  aggregate: [],
}

type Call = { url: string; init: RequestInit }

function fakeFetch(respond: (call: Call) => Response) {
  const calls: Call[] = []
  const fn = (input: RequestInfo | URL, init: RequestInit = {}) => {
    const call = { url: String(input), init }
    calls.push(call)
    return Promise.resolve(respond(call))
  }
  return { calls, fn: fn as typeof fetch }
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } })

describe('fetchDataSource', () => {
  it('POSTs the request as JSON and gives the RowsResponse', async () => {
    const fake = fakeFetch(() => json({ rows: [{ id: 1 }, { id: 2 }], count: 9 }))
    const source = fetchDataSource<{ id: number }>({
      url: '/rows',
      headers: { authorization: 'Bearer t' },
      getRowId: row => String(row.id),
      fetch: fake.fn,
    })
    const signal = new AbortController().signal
    const res = await source.getRows(request, signal)
    expect(res).toEqual({ rows: [{ id: 1 }, { id: 2 }], count: 9 })
    const { url, init } = fake.calls[0]!
    expect(url).toBe('/rows')
    expect(init.method).toBe('POST')
    expect(init.signal).toBe(signal)
    expect(JSON.parse(String(init.body))).toEqual(request)
    expect(new Headers(init.headers).get('content-type')).toBe('application/json')
    expect(new Headers(init.headers).get('authorization')).toBe('Bearer t')
    expect(source.getRowId({ id: 4 })).toBe('4')
  })

  it('with GET, sends the request in the query string', async () => {
    const fake = fakeFetch(() => json({ rows: [] }))
    const source = fetchDataSource({
      url: '/rows?team=a',
      method: 'GET',
      getRowId: String,
      fetch: fake.fn,
    })
    await source.getRows(request, new AbortController().signal)
    const url = new URL(fake.calls[0]!.url, 'http://x')
    expect(url.searchParams.get('team')).toBe('a')
    expect(JSON.parse(url.searchParams.get('q')!)).toEqual(request)
    expect(fake.calls[0]!.init.body).toBeUndefined()
  })

  it('rejects on an HTTP error, so the block fails', async () => {
    const fake = fakeFetch(() => json({ errors: [{ code: 'unknown_column' }] }, 400))
    const source = fetchDataSource({ url: '/rows', getRowId: String, fetch: fake.fn })
    const error = await source
      .getRows(request, new AbortController().signal)
      .catch((e: unknown) => e)
    expect(error).toBeInstanceOf(FetchDataSourceError)
    expect(error).toMatchObject({ status: 400, body: { errors: [{ code: 'unknown_column' }] } })
  })

  it('rejects a body that is not a RowsResponse', async () => {
    const fake = fakeFetch(() => json({ data: [] }))
    const source = fetchDataSource({ url: '/rows', getRowId: String, fetch: fake.fn })
    await expect(source.getRows(request, new AbortController().signal)).rejects.toThrow(/rows/)
  })
})
