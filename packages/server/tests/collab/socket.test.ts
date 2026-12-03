import { once } from 'node:events'
import { afterEach, expect, it } from 'vitest'
import { WebSocket, WebSocketServer } from 'ws'
import { attachSocket, createDocServer, createMemoryStore } from '../../src/index'
import type { ServerMessage } from '../../src/index'
import { newEngine } from '../../../formula-ironcalc/tests/load.ts'

let wss: WebSocketServer | undefined
afterEach(() => wss?.close())

it('serves the collab messages over a WebSocket, with a size limit', async () => {
  const server = createDocServer({ store: createMemoryStore(), engine: newEngine })
  await server.create('d1', {
    sheets: [{ id: 's1', name: 'Sheet1', rows: ['r1'], cols: ['c1'], cells: [] }],
  })
  wss = new WebSocketServer({ port: 0 })
  wss.on('connection', ws => attachSocket(server, ws, { maxBytes: 1000 }))
  await once(wss, 'listening')
  const { port } = wss.address() as { port: number }
  const ws = new WebSocket(`ws://127.0.0.1:${port}`)
  const inbox: ServerMessage[] = []
  const next = () => once(ws, 'message').then(([data]) => inbox.push(JSON.parse(String(data))))
  await once(ws, 'open')
  ws.send(JSON.stringify({ v: 1, type: 'join', docId: 'd1', clientId: 'a', sinceSeq: null }))
  await next()
  expect(inbox[0]).toMatchObject({ type: 'snapshot', seq: 0 })
  ws.send('{not json')
  await next()
  expect(inbox[1]).toMatchObject({ type: 'reject', reason: 'bad_message' })
  ws.send(JSON.stringify({ pad: 'x'.repeat(2000) }))
  await next()
  expect(inbox[2]).toMatchObject({ type: 'reject', reason: 'too_large' })
  const op = { type: 'setCell', sheet: 's1', row: 'r1', col: 'c1', value: 4 }
  ws.send(
    JSON.stringify({
      v: 1,
      type: 'submit',
      docId: 'd1',
      clientId: 'a',
      opId: 'a1',
      baseSeq: 0,
      ops: [op],
    }),
  )
  await next()
  expect(inbox[3]).toMatchObject({ type: 'ops', seq: 1, ops: [op] })
  ws.close()
  // A reconnect sends join and the waiting submits at once.
  const again = new WebSocket(`ws://127.0.0.1:${port}`)
  await once(again, 'open')
  const got: ServerMessage[] = []
  again.on('message', data => got.push(JSON.parse(String(data))))
  again.send(JSON.stringify({ v: 1, type: 'join', docId: 'd1', clientId: 'a', sinceSeq: 1 }))
  const op2 = { ...op, value: 5 }
  again.send(
    JSON.stringify({
      v: 1,
      type: 'submit',
      docId: 'd1',
      clientId: 'a',
      opId: 'a2',
      baseSeq: 1,
      ops: [op2],
    }),
  )
  await once(again, 'message')
  expect(got).toMatchObject([{ type: 'ops', seq: 2, ops: [op2] }])
  again.close()
})
