// The collab server of the leader page, when the browser has no SharedWorker. The first message
// is the doc to start with: the state of the leader page.
import { serveChannel } from './collab-hub.ts'
import { budget } from '../app/examples/demos/budget.ts'
import type { CollabDoc } from '@ember-lattice/server/collab'

self.addEventListener(
  'message',
  (event: MessageEvent<CollabDoc | null>) =>
    serveChannel(event.data?.sheets ? event.data : budget()),
  { once: true },
)
