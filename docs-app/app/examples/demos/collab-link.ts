// The page side of the collab demo (ADR 0025): a `Transport` for `CollabSession` to the server
// in a SharedWorker, or, without SharedWorker, to the leader's server on a BroadcastChannel.
// The page imports no server code: `docs-app/workers/collab-hub.ts` runs only in the workers.
import type { ClientMessage, CollabDoc, ServerMessage } from '@ember-lattice/collab'
import { CHANNEL, type ChannelMessage, type LinkMessage } from './collab-messages.ts'

export type LinkMode = 'shared' | 'broadcast'

export interface LinkOptions {
  mode?: LinkMode
  onMessage: (message: ServerMessage) => void
  /** A new server started (the fallback leader changed): join again. */
  onRestart: () => void
  /** The doc that a new leader starts its server with: the state of this page. */
  seed: () => CollabDoc
}

export interface Link {
  readonly mode: LinkMode
  send(message: ClientMessage): void
  close(): void
}

export const sharedWorkerWorks = () => 'SharedWorker' in globalThis

export function openLink(options: LinkOptions): Link {
  const mode = options.mode ?? (sharedWorkerWorks() ? 'shared' : 'broadcast')
  return mode === 'shared' ? sharedLink(options) : broadcastLink(options)
}

function sharedLink({ onMessage }: LinkOptions): Link {
  const worker = new SharedWorker(
    new URL('../../../workers/collab-hub.shared-worker.ts', import.meta.url),
    { type: 'module', name: 'lattice-collab-demo' },
  )
  const port = worker.port
  port.addEventListener('message', (event: MessageEvent<ServerMessage>) => onMessage(event.data))
  port.start()
  const post = (message: LinkMessage) => port.postMessage(message)
  return {
    mode: 'shared',
    send: post,
    close() {
      // A SharedWorker port sends no close event, so the page says that it goes.
      post({ type: 'bye' })
      port.close()
    },
  }
}

function broadcastLink({ onMessage, onRestart, seed }: LinkOptions): Link {
  const id = crypto.randomUUID()
  const channel = new BroadcastChannel(CHANNEL)
  let closed = false
  let leader: Worker | undefined
  let resign: () => void = () => {}

  channel.addEventListener('message', (event: MessageEvent<ChannelMessage>) => {
    const data = event.data
    if ('hello' in data) onRestart()
    else if ('to' in data && data.to === id) onMessage(data.message)
  })

  // One page holds the lock and runs the server. When it goes, the next page gets the lock.
  void navigator.locks.request(`${CHANNEL}-leader`, () => {
    if (closed) return
    leader = new Worker(new URL('../../../workers/collab-hub.worker.ts', import.meta.url), {
      type: 'module',
    })
    leader.postMessage(seed())
    return new Promise<void>(resolve => (resign = resolve))
  })

  const post = (message: LinkMessage) =>
    channel.postMessage({ from: id, message } satisfies ChannelMessage)
  return {
    mode: 'broadcast',
    send: post,
    close() {
      closed = true
      post({ type: 'bye' })
      leader?.terminate()
      resign()
      channel.close()
    },
  }
}
