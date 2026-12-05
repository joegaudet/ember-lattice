// Issues for the `LatticeBoard` tests. A card has a fixed height and plain text (no button:
// a button in a listbox option is a nested interactive control).
import { tracked } from '@glimmer/tracking'
import type { TOC } from '@ember/component/template-only'
import { LatticeBoard } from '@ember-lattice/ember'

export type Status = 'todo' | 'doing' | 'done'

export interface Issue<S extends string = Status> {
  id: string
  title: string
  status: S
}

export const STATUSES: Status[] = ['todo', 'doing', 'done']
const LABELS: Record<Status, string> = { todo: 'To do', doing: 'Doing', done: 'Done' }

export const statusOf = (issue: Issue) => issue.status
export const statusLabel = (status: Status) => LABELS[status]
export const issueId = (issue: Issue<string>) => issue.id

/** `count` issues in each status: ids `todo-0`, `doing-0`, ... */
export const makeIssues = (count: number, statuses: Status[] = STATUSES): Issue[] =>
  statuses.flatMap(status =>
    Array.from({ length: count }, (_, i) => ({
      id: `${status}-${i}`,
      title: `${LABELS[status]} ${i}`,
      status,
    })),
  )

export interface MoveCall {
  id: string
  toLane: string
  toIndex: number
  fromLane: string
}

/** The data of a board: it applies each move to the items, as an app does. */
export class IssueBoard<S extends string = Status> {
  @tracked issues: Issue<S>[]
  calls: MoveCall[] = []
  /** When set, each move waits for this promise before it applies. */
  gate: Promise<void> | null = null

  constructor(issues: Issue<S>[]) {
    this.issues = issues
  }

  move = (issue: Issue<S>, toLane: S, toIndex: number, fromLane: S) => {
    this.calls.push({ id: issue.id, toLane, toIndex, fromLane })
    if (this.gate === null) return this.apply(issue, toLane, toIndex)
    return this.gate.then(() => this.apply(issue, toLane, toIndex))
  }

  apply(issue: Issue<S>, toLane: S, toIndex: number) {
    const rest = this.issues.filter(i => i.id !== issue.id)
    const inLane = rest.filter(i => i.status === toLane)
    const before = inLane[toIndex]
    const moved = { ...issue, status: toLane }
    const at = before ? rest.indexOf(before) : rest.length
    rest.splice(at, 0, moved)
    this.issues = rest
  }
}

export const IssueCard: TOC<{ Args: { issue: Issue<string> } }> = <template>
  <div class="issue" style="block-size: 40px; box-sizing: border-box; padding: 0.25rem">
    {{@issue.title}}
  </div>
</template>

interface IssueBoardArgs {
  Args: { data: IssueBoard; label: string }
}

/** The issues board in the engine form: `@lanes`, `@laneLabel` and the card in the block. */
export const EngineIssueBoard: TOC<IssueBoardArgs> = <template>
  <LatticeBoard
    @items={{@data.issues}}
    @label={{@label}}
    @getItemId={{issueId}}
    @lanes={{STATUSES}}
    @laneOf={{statusOf}}
    @laneLabel={{statusLabel}}
    @onMove={{@data.move}}
    @estimateSize={{40}}
    as |issue|
  >
    <IssueCard @issue={{issue}} />
  </LatticeBoard>
</template>

/** The same board in the template form: `<b.Lane>` for each lane and `<b.Card>`. */
export const DeclaredIssueBoard: TOC<IssueBoardArgs> = <template>
  <LatticeBoard
    @items={{@data.issues}}
    @label={{@label}}
    @laneOf={{statusOf}}
    @onMove={{@data.move}}
    @estimateSize={{40}}
    as |b|
  >
    <b.Lane @key="todo" @label="To do" />
    <b.Lane @key="doing" @label="Doing" />
    <b.Lane @key="done" @label="Done" />
    <b.Card as |issue|><IssueCard @issue={{issue}} /></b.Card>
  </LatticeBoard>
</template>
