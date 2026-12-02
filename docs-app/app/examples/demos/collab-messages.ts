// The messages between a page and the collab server of the demo (ADR 0025). Both sides import
// this file; it has no code that runs, except the channel name.
import type { ClientMessage, ServerMessage } from '@ember-lattice/collab'

/** A page link sends the collab messages, and `bye` when the page closes it. */
export type LinkMessage = ClientMessage | { type: 'bye' }

/** A message on the BroadcastChannel of the fallback. */
export type ChannelMessage =
  | { from: string; message: LinkMessage }
  | { to: string; message: ServerMessage }
  /** A new leader started the server: each page joins again. */
  | { hello: true }

export const CHANNEL = 'lattice-collab-demo'
