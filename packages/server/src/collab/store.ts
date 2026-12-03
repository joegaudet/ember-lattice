import type { CellChange } from '@ember-lattice/formula'
import type { Axes } from './model'
import type { CollabDoc, CollabOp } from './wire'

/** One sequenced submit: the ops as the server applied them, and the computed changes. */
export interface LogEntry {
  seq: number
  clientId: string
  opId: string
  ops: CollabOp[]
  changes: CellChange[]
}

/** The doc after `seq`, with the full row and column order (the tombstones). */
export interface Snapshot {
  seq: number
  doc: CollabDoc
  axes: Axes
}

/**
 * Where the server keeps the op log and the snapshots. A doc exists when it has a snapshot.
 * Every method can be async, so a database can implement it.
 */
export interface CollabStore {
  append(docId: string, entry: LogEntry): Promise<void>
  /** The entries with `afterSeq < seq <= upToSeq`, in order. */
  entries(docId: string, afterSeq: number, upToSeq?: number): Promise<LogEntry[]>
  saveSnapshot(docId: string, snapshot: Snapshot): Promise<void>
  /** The last snapshot with `seq <= atOrBefore` (default: the last one). */
  snapshot(docId: string, atOrBefore?: number): Promise<Snapshot | undefined>
}

/** A store in memory, for tests and for one process. */
export function createMemoryStore(): CollabStore {
  const logs = new Map<string, LogEntry[]>()
  const snapshots = new Map<string, Snapshot[]>()
  return {
    async append(docId, entry) {
      const log = logs.get(docId) ?? []
      log.push(structuredClone(entry))
      logs.set(docId, log)
    },
    async entries(docId, afterSeq, upToSeq = Infinity) {
      const log = logs.get(docId) ?? []
      return structuredClone(log.filter(e => e.seq > afterSeq && e.seq <= upToSeq))
    },
    async saveSnapshot(docId, snapshot) {
      const list = snapshots.get(docId) ?? []
      list.push(structuredClone(snapshot))
      list.sort((a, b) => a.seq - b.seq)
      snapshots.set(docId, list)
    },
    async snapshot(docId, atOrBefore = Infinity) {
      const found = (snapshots.get(docId) ?? []).filter(s => s.seq <= atOrBefore).at(-1)
      return found && structuredClone(found)
    },
  }
}
