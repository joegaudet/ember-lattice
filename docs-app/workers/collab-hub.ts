// The collab server of the sheet demo (ADR 0025): the real `createDocServer` of
// `@ember-lattice/server`, with IronCalc as its engine and the op log in memory. It runs in a
// SharedWorker, so every window of the guide on one origin shares it. Without SharedWorker, one
// window is the leader and runs it in a worker, and the others talk to it on a BroadcastChannel.
import { createDocServer, createMemoryStore } from '@ember-lattice/server/collab'
import type { CollabDoc, ServerMessage } from '@ember-lattice/server/collab'
import { createIronCalcEngine } from '@ember-lattice/formula-ironcalc'
import { budget } from '../app/examples/demos/budget.ts'
import {
  CHANNEL,
  type ChannelMessage,
  type LinkMessage,
} from '../app/examples/demos/collab-messages.ts'

export function createHub(seed: CollabDoc = budget()) {
  const server = createDocServer({ store: createMemoryStore(), engine: createIronCalcEngine })
  const docs = new Map<string, Promise<void>>()

  return {
    /** One page. Its first join makes the doc, from the seed. */
    connect(send: (message: ServerMessage) => void) {
      const conn = server.connect(send)
      return async (message: LinkMessage) => {
        if (message.type === 'bye') return conn.close()
        if (message.type === 'join' && !docs.has(message.docId)) {
          docs.set(message.docId, server.create(message.docId, structuredClone(seed)))
        }
        await docs.get(message.docId)
        await conn.receive(message)
      }
    },
  }
}

/** The SharedWorker: one port for each page. */
export function servePorts(scope: EventTarget) {
  const hub = createHub()
  scope.addEventListener('connect', event => {
    const port = (event as MessageEvent).ports[0]!
    const receive = hub.connect(message => port.postMessage(message))
    port.addEventListener('message', (e: MessageEvent<LinkMessage>) => void receive(e.data))
    port.start()
  })
}

/** The fallback: the leader's worker serves every page on the BroadcastChannel. */
export function serveChannel(seed: CollabDoc) {
  const hub = createHub(seed)
  const channel = new BroadcastChannel(CHANNEL)
  const links = new Map<string, (message: LinkMessage) => Promise<void>>()
  channel.addEventListener('message', (event: MessageEvent<ChannelMessage>) => {
    const data = event.data
    if (!('from' in data)) return
    let receive = links.get(data.from)
    if (!receive) {
      receive = hub.connect(message => channel.postMessage({ to: data.from, message }))
      links.set(data.from, receive)
    }
    void receive(data.message)
  })
  channel.postMessage({ hello: true } satisfies ChannelMessage)
}
