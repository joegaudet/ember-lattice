// The tasks of the task tracker, and their save. An edit makes a new list, as an app does after
// a save. The grid shows the new list.
import { tracked } from '@glimmer/tracking'
import type { GridRow } from '@ember-lattice/ember'

export interface Task {
  id: string
  title: string
  status: string
  owner: string
  tags: string[]
  priority: number
  due: string
  progress: number
}

export const STATUSES = ['To do', 'Doing', 'Blocked', 'Done'] as const
export const OWNERS = ['Ada Lovelace', 'Grace Hopper', 'Alan Turing', 'Katherine Johnson'] as const
export const TAGS = ['bug', 'docs', 'design', 'ops', 'a11y', 'perf'] as const

const pad = (n: number) => String(n).padStart(2, '0')
export const toIso = (date: Date) =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`
export function fromIso(text: string): Date | undefined {
  const [y, m, d] = text.split('-').map(Number)
  return y && m && d ? new Date(y, m - 1, d) : undefined
}
export const initialsOf = (name: unknown) =>
  String(name ?? '')
    .split(' ')
    .map(part => part[0] ?? '')
    .join('')

const TITLES = [
  'Write the release notes',
  'Fix the login redirect',
  'Draw the empty state',
  'Rotate the API keys',
  'Check the focus order',
  'Cache the search results',
  'Update the install guide',
  'Fix the date parse',
  'Make the icons solid',
  'Move the jobs to a queue',
  'Add labels to the charts',
  'Cut the bundle size',
]

export const tasks = (): Task[] =>
  TITLES.map((title, i) => ({
    id: `t${i + 1}`,
    title,
    status: STATUSES[i % STATUSES.length]!,
    owner: OWNERS[i % OWNERS.length]!,
    tags: [TAGS[i % TAGS.length]!, ...(i % 3 === 0 ? [TAGS[(i + 2) % TAGS.length]!] : [])],
    priority: (i % 5) + 1,
    due: `2026-12-${pad(3 + i * 2)}`,
    progress: STATUSES[i % STATUSES.length] === 'Done' ? 100 : (i * 17) % 90,
  }))

export const taskId = (task: Task) => task.id

/** Makes a number from the text of a key or a paste. */
export const toNumber = (text: string) => Number(text)

export class TaskList {
  @tracked rows = tasks()

  /** Save one value: here, a new list. In an app, a request to the server. */
  onCellEdit = (row: GridRow, columnId: string, value: unknown) => {
    this.rows = this.rows.map(task => (task.id === row.id ? { ...task, [columnId]: value } : task))
  }
}
