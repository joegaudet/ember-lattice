import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { Badge, Card, Item } from '@ember-joinery/ember'
import { LatticeBoard } from '@ember-lattice/ember'
import { TASK_ALLOW_LIST, type Task, type TaskStatus } from './demos/datasets.ts'
import { workerSource } from './demos/worker-source.ts'

const LABELS: Record<TaskStatus, string> = { todo: 'To do', doing: 'Doing', done: 'Done' }
const idOf = (task: Task) => String(task.id)
const statusOf = (task: Task) => task.status
const cardLabel = (task: Task) => task.title

/** A board over the demo server: a drag to a lane is an update of the task's status. */
export default class Kanban extends Component {
  @tracked tasks: Task[] = []
  @tracked saved = 'No changes yet.'

  source = workerSource<Task>('tasks', 30, TASK_ALLOW_LIST)

  constructor(owner: unknown, args: object) {
    super(owner as never, args as never)
    registerDestructor(this, () => this.source.terminate())
    void this.load()
  }

  async load() {
    const response = await this.source.getRows(
      {
        v: 1,
        range: { start: 0, end: 100 },
        sort: [{ column: 'id', dir: 'asc' }],
        filter: null,
        group: { by: [], keys: [] },
        aggregate: [],
      },
      new AbortController().signal,
    )
    if (!this.isDestroying) this.tasks = response.rows
  }

  /** The board shows the move at once. The server saves it, or the card goes back. */
  move = async (task: Task, toLane: TaskStatus, toIndex: number) => {
    const before = this.tasks
    const rest = before.filter(t => t.id !== task.id)
    const inLane = rest.filter(t => t.status === toLane)
    const next = inLane[toIndex]
    rest.splice(next ? rest.indexOf(next) : rest.length, 0, { ...task, status: toLane })
    this.tasks = rest
    const { results } = await this.source.mutate!([
      { type: 'update', id: idOf(task), changes: { status: toLane } },
    ])
    if (this.isDestroying) return
    if (results[0]?.status === 'ok') this.saved = `Saved: “${task.title}” is in ${LABELS[toLane]}.`
    else {
      this.tasks = before
      this.saved = `Not saved: “${task.title}” went back.`
    }
  }

  <template>
    <Card class='demo-shell' as |c|>
      <c.Header>
        <c.Title>Tasks</c.Title>
        <c.Description>Drag a card to another lane, or press Space on a card.</c.Description>
      </c.Header>
      <c.Content>
        <div class='demo-frame demo-frame-tall demo-board'>
          <LatticeBoard
            @items={{this.tasks}}
            @label='Tasks by status'
            @laneOf={{statusOf}}
            @cardLabel={{cardLabel}}
            @onMove={{this.move}}
            @estimateSize={{64}}
            @headingLevel={{2}}
            as |b|
          >
            <b.Lane @key='todo' @label='To do' />
            <b.Lane @key='doing' @label='Doing' />
            <b.Lane @key='done' @label='Done' />
            <b.Card as |task|>
              <Item @variant='outline' @size='sm' class='demo-tile' as |i|>
                <i.Content>
                  <i.Title>{{task.title}}</i.Title>
                  <i.Description>{{task.owner}}</i.Description>
                </i.Content>
              </Item>
            </b.Card>
          </LatticeBoard>
        </div>
      </c.Content>
      <c.Footer class='demo-meta'>
        <Badge @variant='secondary' data-test-saved>{{this.saved}}</Badge>
      </c.Footer>
    </Card>
  </template>
}
