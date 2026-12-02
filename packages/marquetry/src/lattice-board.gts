import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeBoard as Board } from '@ember-lattice/ember'
import type { LatticeDefinitions } from './catalog.ts'
import type { SignatureOf } from './types.ts'

type Signature = SignatureOf<LatticeDefinitions['LatticeBoard']>
type Card = Signature['Args']['props']['cards'][number]

const cardId = (card: Card) => card.id
const laneOf = (card: Card) => card.lane

/** The cards after a move: the card leaves its place and goes to `toIndex` in `toLane`. */
export function moveCard(cards: readonly Card[], id: string, toLane: string, toIndex: number) {
  const card = cards.find(c => c.id === id)
  if (!card) return [...cards]
  const rest = cards.filter(c => c.id !== id)
  const before = rest.filter(c => c.lane === toLane)[toIndex]
  const at = before ? rest.indexOf(before) : rest.length
  rest.splice(at, 0, { ...card, lane: toLane })
  return rest
}

/** The registry component of `LatticeBoard`: the lanes and cards of the spec. */
export default class LatticeBoard extends Component<Signature> {
  /** The cards when the spec does not bind `cards`. */
  @tracked private local: Card[] | null = null

  get cards(): readonly Card[] {
    return this.local ?? this.args.props.cards
  }

  get laneKeys() {
    return this.args.props.lanes.map(lane => lane.key)
  }

  laneLabel = (key: string) => this.args.props.lanes.find(lane => lane.key === key)?.label ?? key

  move = (card: Card, toLane: string, toIndex: number, fromLane: string) => {
    const next = moveCard(this.cards, card.id, toLane, toIndex)
    if (Object.hasOwn(this.args.bindings, 'cards')) this.args.update('cards', next)
    else this.local = next
    return this.args.emit('move', { id: card.id, toLane, toIndex, fromLane })
  }

  <template>
    <Board
      @items={{this.cards}}
      @label={{@props.label}}
      @getItemId={{cardId}}
      @lanes={{this.laneKeys}}
      @laneOf={{laneOf}}
      @laneLabel={{this.laneLabel}}
      @onMove={{this.move}}
      ...attributes
      as |card|
    >
      <div class='lt-mq-card'>
        <strong>{{card.title}}</strong>
        {{#if card.description}}
          <p>{{card.description}}</p>
        {{/if}}
      </div>
    </Board>
  </template>
}
