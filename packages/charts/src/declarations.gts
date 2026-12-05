// The declarations of `LatticeChart` in the template form (ADR 0028, FR-11): `<c.Category>` and
// `<c.Series>`. A declaration renders no element. The chart renders its block before its
// `figure`, and each declaration adds itself to the registry of the chart. The chart reads the
// registry after the block, as the grid reads its columns, so the first render has the series.
import Component from '@glimmer/component'
import { hash as record } from '@ember/helper'
import type { TOC } from '@ember/component/template-only'
import type Owner from '@ember/owner'
import type { ComponentLike, WithBoundArgs } from '@glint/template'
import { DeclarationRegistry } from '@ember-lattice/ember'
import type { Registered } from '@ember-lattice/ember'

export interface LatticeChartSeriesSignature {
  Args: {
    /** The ID of a number column of the table. */
    column: string
    /** The series name: the tooltip, the description and the data table. Default: the column header. */
    label?: string
    /** The series color, a CSS color. Default: `var(--chart-<n>)`, from the place of the series. */
    color?: string
  }
}

export interface LatticeChartCategorySignature {
  Args: {
    /** The ID of the column of the x-axis labels. */
    column: string
    /** The name of the category: the description and the data table. Default: the column header. */
    label?: string
  }
}

/** The declarations that `LatticeChart` yields. */
export interface ChartDeclarations {
  /** The column of the x-axis labels. */
  Category: ComponentLike<LatticeChartCategorySignature>
  /** One series. The series show in template order. */
  Series: ComponentLike<LatticeChartSeriesSignature>
}

/** A declaration in the registry of a chart. */
export interface DeclaredPart extends Registered {
  readonly kind: 'category' | 'series'
  readonly column: string
  readonly label: string | undefined
  readonly color: string | undefined
}

export type ChartRegistry = DeclarationRegistry<DeclaredPart>

export const chartRegistry = (): ChartRegistry => new DeclarationRegistry<DeclaredPart>()

interface Registers {
  registry: ChartRegistry
}

type SeriesArgs = LatticeChartSeriesSignature['Args'] & Registers
type CategoryArgs = LatticeChartCategorySignature['Args'] & Registers

export class SeriesDeclaration extends Component<{ Args: SeriesArgs }> implements DeclaredPart {
  /** A comment node: the place of the declaration in the template. */
  readonly marker = document.createComment('')
  readonly kind = 'series'

  constructor(owner: Owner, args: SeriesArgs) {
    super(owner, args)
    args.registry.add(this)
  }

  override willDestroy() {
    super.willDestroy()
    this.args.registry.remove(this)
  }

  get column(): string {
    return this.args.column
  }

  get label(): string | undefined {
    return this.args.label
  }

  get color(): string | undefined {
    return this.args.color
  }

  <template>{{~this.marker~}}</template>
}

export class CategoryDeclaration extends Component<{ Args: CategoryArgs }> implements DeclaredPart {
  readonly marker = document.createComment('')
  readonly kind = 'category'
  readonly color = undefined

  constructor(owner: Owner, args: CategoryArgs) {
    super(owner, args)
    args.registry.add(this)
  }

  override willDestroy() {
    super.willDestroy()
    this.args.registry.remove(this)
  }

  get column(): string {
    return this.args.column
  }

  get label(): string | undefined {
    return this.args.label
  }

  <template>{{~this.marker~}}</template>
}

/** The declarations of the chart, curried with its registry. */
export interface DeclareParts {
  Category: WithBoundArgs<typeof CategoryDeclaration, 'registry'>
  Series: WithBoundArgs<typeof SeriesDeclaration, 'registry'>
}

/** Yields the declarations: each one adds itself to the registry. */
export const DeclareMode: TOC<{
  Args: { registry: ChartRegistry }
  Blocks: { default: [DeclareParts] }
}> = <template>
  {{~yield
    (record
      Category=(component CategoryDeclaration registry=@registry)
      Series=(component SeriesDeclaration registry=@registry)
    )
  ~}}
</template>
