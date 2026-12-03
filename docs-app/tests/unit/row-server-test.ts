import { module, test } from 'qunit'
import { evaluate, type Row, type RowsRequest } from '@ember-lattice/protocol'
import { toRowsRequest } from '@ember-lattice/data'
import { createRowServer, type ServerMessage } from '../../workers/row-server.ts'
import {
  DATASETS,
  TRADE_AGGREGATE,
  TRADE_ALLOW_LIST,
  TRADE_GROUP_BY,
} from 'docs-app/examples/demos/datasets'

/** The server of the trades, with no latency, and the messages that it sent. */
function trades(count: number, tickEvery = 400) {
  const sent: ServerMessage[] = []
  const options = { ...DATASETS.trades(count), latency: () => 0, tickEvery }
  const rows = structuredClone(options.rows)
  const send = createRowServer(options, m => sent.push(m))
  const answer = async (id: number) => {
    while (!sent.some(m => 'id' in m && m.id === id)) await new Promise(r => setTimeout(r, 5))
    return sent.find(m => 'id' in m && m.id === id)!
  }
  return { sent, send, answer, rows }
}

/** A request as the server row model makes it. */
const levelRequest = (keys: string[], start = 0) =>
  toRowsRequest(
    { grouping: TRADE_GROUP_BY },
    {
      range: { start, end: start + 100 },
      keys,
      aggregate: TRADE_AGGREGATE,
      count: start === 0,
    },
  )

module('Unit | demo row server', function () {
  test('each answer is the answer of `evaluate` over all rows', async function (assert) {
    const { send, answer, rows } = trades(2000)
    const requests: RowsRequest[] = [
      levelRequest([]),
      levelRequest(['North']),
      levelRequest(['North', 'Desk 3']),
      { ...levelRequest(['South', 'Desk 1']), sort: [{ column: 'qty', dir: 'desc' }] },
      { ...levelRequest([]), group: { by: [], keys: [] }, range: { start: 100, end: 200 } },
    ]
    for (const [i, request] of requests.entries()) {
      send({ type: 'rows', id: i, request })
      const m = await answer(i)
      assert.strictEqual(m.type, 'rows')
      if (m.type === 'rows') {
        assert.deepEqual(m.response, evaluate(request, rows, TRADE_ALLOW_LIST), `request ${i}`)
      }
    }
  })

  test('the first level of the grid is ready before the first request', async function (assert) {
    const { sent, send, answer } = trades(100_000)
    const ready = sent.find(m => m.type === 'ready')
    assert.ok(ready, 'the server says that it is ready after it computed the first level')
    send({ type: 'rows', id: 1, request: levelRequest([]) })
    const m = await answer(1)
    assert.true(
      m.type === 'rows' && m.ms < 20,
      `the answer came from the cache in ${m.type === 'rows' ? Math.round(m.ms) : '?'} ms`,
    )
  })

  test('a cancel drops a request that did not run, and a bad request gets the issues', async function (assert) {
    const { sent, send, answer } = trades(100)
    send({ type: 'rows', id: 1, request: levelRequest([]) })
    send({ type: 'cancel', id: 1 })
    send({
      type: 'rows',
      id: 2,
      request: { ...levelRequest([]), sort: [{ column: 'nope', dir: 'asc' }] },
    })
    const m = await answer(2)
    assert.strictEqual(m.type, 'error')
    if (m.type === 'error') assert.ok(m.issues.length > 0, 'the parser issues')
    assert.notOk(
      sent.some(x => 'id' in x && x.id === 1),
      'no answer for the cancelled request',
    )
  })

  test('a tick changes rows that the page got, and names their group', async function (assert) {
    const { sent, send, answer } = trades(400, 10)
    send({ type: 'rows', id: 1, request: levelRequest(['North', 'Desk 1']) })
    await answer(1)
    send({ type: 'ticks', on: true })
    while (!sent.some(m => m.type === 'tx')) await new Promise(r => setTimeout(r, 5))
    send({ type: 'ticks', on: false })
    const tx = sent.find(m => m.type === 'tx')!
    assert.true(tx.type === 'tx' && tx.tx.route?.join() === 'North,Desk 1')
    const rows = tx.type === 'tx' ? (tx.tx.update ?? []) : []
    assert.true(rows.length > 0 && rows.every((r: Row) => r['region'] === 'North'))
  })
})
