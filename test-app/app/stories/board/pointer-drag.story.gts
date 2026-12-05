// LatticeBoard: drag a card to another lane with the pointer. A press becomes a drag after
// 4 px, a line shows the drop place, and the drop calls @onMove. Each render gets new data.
// The board declares its lanes in the template (`<b.Lane>`) and its card content (`<b.Card>`).
import Component from '@glimmer/component'
import { LatticeBoard } from '@ember-lattice/ember'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { drag, query, until } from '../play.ts'
import Surface from '../surface.gts'
import { IssueBoard, IssueCard, makeIssues, statusOf } from 'test-app/board/fixtures'
import type { Issue, Status } from 'test-app/board/fixtures'
import ListStyles from 'test-app/list/list-styles'
import BoardStyles from 'test-app/board/board-styles'

type OnMove = (issue: Issue, toLane: Status, toIndex: number, fromLane: Status) => unknown

class DragBoard extends Component<{ Args: { label: string; count: number; onMove: OnMove } }> {
  data = new IssueBoard(makeIssues(this.args.count))

  move = (issue: Issue, toLane: Status, toIndex: number, fromLane: Status) => {
    this.args.onMove(issue, toLane, toIndex, fromLane)
    return this.data.move(issue, toLane, toIndex, fromLane)
  }

  <template>
    <ListStyles />
    <BoardStyles />
    <Surface
      @title="Pointer drag"
      @caption="Drag a card to another lane. A line shows where the card goes."
    >
      <LatticeBoard
        @items={{this.data.issues}}
        @label={{@label}}
        @laneOf={{statusOf}}
        @onMove={{this.move}}
        @estimateSize={{40}}
        as |b|
      >
        <b.Lane @key="todo" @label="To do" />
        <b.Lane @key="doing" @label="Doing" />
        <b.Lane @key="done" @label="Done" />
        <b.Card as |issue|><IssueCard @issue={{issue}} /></b.Card>
      </LatticeBoard>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Board/Pointer drag',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Issues by status' },
    count: { type: 'number', label: 'Cards in each lane', defaultValue: 3, min: 2, max: 20 },
  }),
  actions: createStoryActions({
    onMove: (issue: Issue, toLane: Status, toIndex: number) =>
      `move ${issue.id} to ${toLane} at ${toIndex}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    const card = (id: string) => `.lt-list-item[data-item-id="${id}"]`
    await step('a drag moves the To do 0 card into the Doing lane, before Doing 1', async () => {
      const target = query(element, card('doing-1')).getBoundingClientRect()
      await drag(query(element, card('todo-0')), {
        x: target.left + target.width / 2,
        y: target.top + 2,
      })
      const moved = `.lt-board-lane[data-lane="doing"] ${card('todo-0')}`
      await until(() => element.querySelector(moved) !== null, 'the card in Doing')
      const ids = [...element.querySelectorAll('.lt-board-lane[data-lane="doing"] .lt-list-item')]
        .sort((a, b) => Number(a.getAttribute('data-index')) - Number(b.getAttribute('data-index')))
        .map(item => item.getAttribute('data-item-id'))
      if (ids[1] !== 'todo-0') throw new Error(`the Doing lane is ${ids.join(', ')}`)
    })
    await step('the drag preview and the drop line go away', async () => {
      await until(
        () =>
          element.querySelector('.lt-board-drag-preview, .lt-board-drop-line') === null &&
          document.querySelector('.lt-board-drag-preview') === null,
        'no drag preview',
      )
    })
  },
}

export const template = <template>
  <DragBoard
    @label={{story.props.label}}
    @count={{story.props.count}}
    @onMove={{story.actions.onMove}}
  />
</template>
