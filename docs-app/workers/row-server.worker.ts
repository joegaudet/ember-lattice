// The demo server in a module worker (ADR 0025). The first message names the data set.
import { createRowServer, type ClientMessage } from './row-server.ts'
import { DATASETS, type InitMessage } from '../app/examples/demos/datasets.ts'

let handle: ((message: ClientMessage) => void) | undefined

self.addEventListener('message', (event: MessageEvent<InitMessage | ClientMessage>) => {
  const message = event.data
  if (message.type === 'init') {
    handle ??= createRowServer(DATASETS[message.dataset](message.count), m => self.postMessage(m))
  } else handle?.(message)
})
