// The declarations of the board in the template form (ADR 0028, FR-10): `<b.Lane>` and
// `<b.Card>`. A declaration renders no element.
//
// The board yields its block in three modes, with the same names:
// - declare: before `div.lt-board`. Each `<b.Lane>` adds itself to the registry, and renders one
//   comment node that gives its place in the template. `<b.Card>` renders nothing.
// - header: in the title of a lane with a `<:header>` block. Only that lane renders its block.
// - card: in each card and in the drag preview. Only `<b.Card>` renders its block, with the item.
// Glimmer cannot give a block to another component as a value, so the board renders the block
// again in each place that needs the content of a declaration.
import Component from '@glimmer/component'
import { hash } from '@ember/helper'
import type { TOC } from '@ember/component/template-only'
import type Owner from '@ember/owner'
import type { ComponentLike, WithBoundArgs } from '@glint/template'
import { ColumnRegistry } from '../grid/columns/registry.ts'

/** What the `<:header>` block of a lane gets. */
export interface BoardLaneHeaderBlock<K> {
  /** The lane key: `@key`. */
  key: K
  /** The lane name: `@label`. */
  label: string
  /** The number of cards in the lane. */
  count: number
}

export interface LatticeBoardLaneSignature<K> {
  Args: {
    /** The lane key: the value that `@laneOf` gives for the items of the lane. */
    key: K
    /** The lane name: the title, the name of the lane listbox and the text of the announcements. */
    label: string
  }
  Blocks: {
    /** The content of the lane title, in place of the label and the count. */
    header: [BoardLaneHeaderBlock<K>]
  }
}

export interface LatticeBoardCardSignature<T> {
  Blocks: {
    /** The content of a card, for each item. */
    default: [item: T]
  }
}

/** The declarations that the board yields in the template form. */
export interface BoardDeclarations<T, K> {
  /** One lane. The lanes show in template order. */
  Lane: ComponentLike<LatticeBoardLaneSignature<K>>
  /** The content of each card. */
  Card: ComponentLike<LatticeBoardCardSignature<T>>
}

/** A lane in the registry of a board. */
export interface DeclaredLane {
  readonly marker: Node
  readonly key: unknown
  readonly label: string
  /** True when the declaration has a `<:header>` block. */
  readonly hasHeader: boolean
}

export type LaneRegistry = ColumnRegistry<DeclaredLane>

export const laneRegistry = (): LaneRegistry => new ColumnRegistry<DeclaredLane>()

type LaneArgs = LatticeBoardLaneSignature<unknown>['Args']

const eq = (a: unknown, b: unknown) => Object.is(a, b)

// Declare mode ------------------------------------------------------------------------------

export class LaneDeclaration
  extends Component<{
    Args: LaneArgs & { registry: LaneRegistry }
    Blocks: LatticeBoardLaneSignature<unknown>['Blocks']
  }>
  implements DeclaredLane
{
  /** A comment node: the place of the declaration in the template. */
  readonly marker = document.createComment('')
  /** A plain field: the template sets it before the board reads the lanes. */
  hasHeader = false

  constructor(owner: Owner, args: LaneArgs & { registry: LaneRegistry }) {
    super(owner, args)
    args.registry.add(this)
  }

  override willDestroy() {
    super.willDestroy()
    this.args.registry.remove(this)
  }

  get key(): unknown {
    return this.args.key
  }

  get label(): string {
    return this.args.label
  }

  /** The blocks are fixed for one invocation, so the first render sets this once. */
  noteHeader = (header: boolean) => {
    this.hasHeader = header
  }

  <template>
    {{~this.marker~}}
    {{~this.noteHeader (has-block 'header')~}}
  </template>
}

/** A declaration that renders nothing in this mode. */
const Nothing: TOC<{ Args: Partial<LaneArgs> }> = <template></template>

/** The declarations of declare mode. */
export interface DeclareParts {
  Lane: WithBoundArgs<typeof LaneDeclaration, 'registry'>
  Card: typeof Nothing
}

/** Yields the declarations of declare mode: each lane adds itself to the registry. */
export const DeclareMode: TOC<{
  Args: { registry: LaneRegistry }
  Blocks: { default: [DeclareParts] }
}> = <template>
  {{~yield (hash Lane=(component LaneDeclaration registry=@registry) Card=Nothing)~}}
</template>

// Header mode and card mode -----------------------------------------------------------------

const HeaderLane: TOC<{
  Args: LaneArgs & { target: unknown; ctx: BoardLaneHeaderBlock<unknown> }
  Blocks: LatticeBoardLaneSignature<unknown>['Blocks']
}> = <template>
  {{~#if (eq @key @target)~}}
    {{~yield @ctx to='header'~}}
  {{~/if~}}
</template>

/** Yields the declarations of header mode: only the lane `@target` renders its `<:header>`. */
export const HeaderMode: TOC<{
  Args: { target: unknown; ctx: BoardLaneHeaderBlock<unknown> }
  Blocks: {
    default: [{ Lane: WithBoundArgs<typeof HeaderLane, 'target' | 'ctx'>; Card: typeof Nothing }]
  }
}> = <template>
  {{~yield (hash Lane=(component HeaderLane target=@target ctx=@ctx) Card=Nothing)~}}
</template>

const CardItem: TOC<{ Args: { item: unknown }; Blocks: { default: [unknown] } }> = <template>
  {{~yield @item~}}
</template>

/** Yields the declarations of card mode: only `<b.Card>` renders its block, with `@item`. */
export const CardMode: TOC<{
  Args: { item: unknown }
  Blocks: {
    default: [{ Lane: typeof Nothing; Card: WithBoundArgs<typeof CardItem, 'item'> }]
  }
}> = <template>{{~yield (hash Lane=Nothing Card=(component CardItem item=@item))~}}</template>
