import type { DocServer } from './server'

/** The part of a `ws` WebSocket (or a like socket) that `attachSocket` uses. */
export interface SocketLike {
  send(data: string): void
  on(event: 'message', listener: (data: unknown) => void): unknown
  on(event: 'close', listener: () => void): unknown
}

/**
 * Connects one socket to the doc server. Each message is JSON text. A message larger than
 * `maxBytes` (default 1 MB) or one that is not JSON gets a reject and is not parsed further.
 * Authenticate the socket before you attach it: the server trusts the client ID of the join.
 */
export function attachSocket(
  server: DocServer,
  socket: SocketLike,
  options: { maxBytes?: number } = {},
): void {
  const { maxBytes = 1_000_000 } = options
  const conn = server.connect(message => socket.send(JSON.stringify(message)))
  const reject = (reason: string) =>
    socket.send(JSON.stringify({ v: 1, type: 'reject', docId: '', opId: null, reason }))
  socket.on('message', data => {
    const raw = String(data)
    if (raw.length > maxBytes) return reject('too_large')
    let input: unknown
    try {
      input = JSON.parse(raw)
    } catch {
      return reject('bad_message')
    }
    void conn.receive(input)
  })
  socket.on('close', () => conn.close())
}
