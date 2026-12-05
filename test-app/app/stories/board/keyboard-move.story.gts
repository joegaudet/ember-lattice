// LatticeBoard: issues in three lanes. Drag a card, or pick it up with Space and move it with
// the arrow keys. Each story render gets new data, so a move does not stay for the next render.
// The board declares its lanes in the template (`<b.Lane>`) and its card content (`<b.Card>`).
import Component from '@glimmer/component'
import { LatticeBoard } from '@ember-lattice/ember'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { press, query, until } from '../play.ts'
import { IssueBoard, IssueCard, makeIssues, statusOf } from 'test-app/board/fixtures'
import type { Issue, Status } from 'test-app/board/fixtures'
import ListStyles from 'test-app/list/list-styles'
import BoardStyles from 'test-app/board/board-styles'

type OnMove = (issue: Issue, toLane: Status, toIndex: number, fromLane: Status) => unknown

class IssuesBoard extends Component<{ Args: { label: string; onMove: OnMove } }> {
  data = new IssueBoard(makeIssues(5))

  move = (issue: Issue, toLane: Status, toIndex: number, fromLane: Status) => {
    this.args.onMove(issue, toLane, toIndex, fromLane)
    return this.data.move(issue, toLane, toIndex, fromLane)
  }

  <template>
    <ListStyles />
    <BoardStyles />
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
  </template>
}

export const story = {
  name: 'Lattice/Board/Keyboard move',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Issues by status' },
  }),
  actions: createStoryActions({
    onMove: (issue: Issue, toLane: Status, toIndex: number) =>
      `move ${issue.id} to ${toLane} at ${toIndex}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('Space, ArrowRight and Space move a card to the Doing lane', async () => {
      query(element, '.lt-list-item[data-item-id="todo-0"]').focus()
      for (const key of [' ', 'ArrowRight', ' ']) await press(key)
      const card = '.lt-board-lane[data-lane="doing"] .lt-list-item[data-item-id="todo-0"]'
      await until(() => element.querySelector(card) !== null, 'the card in Doing')
    })
  },
}

export const template = <template>
  <IssuesBoard @label={{story.props.label}} @onMove={{story.actions.onMove}} />
</template>
