// Helpers for the data stories: a source that answers after a delay, the folder tree of the
// server tree story, and the scroll and text checks of the play functions.
import type { DataSource } from '@ember-lattice/data'
import type { AllowList, RowsRequest } from '@ember-lattice/protocol'
import { tick } from '../play.ts'

/**
 * A source that answers each request after `delay()` ms, with a native timer. The timer is not
 * a test waiter, so a play function can see the skeleton rows while a block loads.
 */
export function delayedSource<Row>(
  inner: DataSource<Row>,
  delay: () => number,
  onRequest: (request: RowsRequest) => unknown = () => {},
): DataSource<Row> {
  return {
    capabilities: inner.capabilities,
    getRowId: row => inner.getRowId(row),
    subscribe: inner.subscribe ? onChange => inner.subscribe!(onChange) : undefined,
    getRows: (request, signal) => {
      onRequest(request)
      return new Promise<void>(resolve => setTimeout(resolve, delay())).then(() =>
        inner.getRows(request, signal),
      )
    },
  }
}

/** The text of a cell, from the aria row index and the column id. */
export const cellText = (root: HTMLElement, ariaRow: number, column: string) =>
  root
    .querySelector(
      `.lt-body .lt-row[aria-rowindex="${ariaRow}"] [data-column-id="${CSS.escape(column)}"]`,
    )
    ?.textContent?.trim()

/** The body row with an aria row index. */
export const rowAt = (root: HTMLElement, ariaRow: number) =>
  root.querySelector<HTMLElement>(`.lt-body .lt-row[aria-rowindex="${ariaRow}"]`)

/** Scrolls an element to a top offset, and sends the scroll event. */
export async function scrollTop(el: HTMLElement, top: number): Promise<void> {
  el.scrollTop = top
  el.dispatchEvent(new Event('scroll'))
  await tick()
}

export interface Folder {
  id: number
  parent_id: number | null
  name: string
  size: number
}

export const folderAllowList: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true },
  { name: 'parent_id', type: 'number', parent: true },
  { name: 'name', type: 'string', sort: true },
  { name: 'size', type: 'number', sort: true },
]

export const folders: Folder[] = [
  { id: 1, parent_id: null, name: 'docs', size: 10 },
  { id: 2, parent_id: null, name: 'src', size: 20 },
  { id: 3, parent_id: null, name: 'empty', size: 5 },
  { id: 4, parent_id: 2, name: 'api', size: 7 },
  { id: 5, parent_id: 2, name: 'ui', size: 3 },
  { id: 6, parent_id: 1, name: 'readme', size: 1 },
  { id: 8, parent_id: 4, name: 'v1', size: 2 },
  { id: 9, parent_id: 4, name: 'v2', size: 6 },
]
