import { ComponentHarness, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Selector } from '@harnessed-ts/core'
import { byLabel, PREFIX, pageDocument } from '../in-page.ts'

/** The marks that a sparkline draws. */
export interface SparklineShape {
  /** The number of paths of all kinds. */
  paths: number
  /** The number of line paths (`.lt-sparkline-line`). */
  lines: number
  /** The number of area paths (`.lt-sparkline-area`). */
  areas: number
  /** The `y` of each rect (a column or a bar), in order. */
  rects: number[]
  /** The number of dots (one value shows as a dot). */
  dots: number
}

/**
 * A sparkline (`Sparkline`, or a sparkline cell): an SVG image (`role=img`) whose accessible name
 * tells its minimum, maximum and last value. Use `SparklineHarness.inCell(env, grid, row,
 * column)` for a cell of a grid, or `SparklineHarness.all(env)` for all sparklines. The reads
 * need an in-page driver (`@harnessed-ts/ember`, `@harnessed-ts/dom`).
 */
@Harness({ host: role('img') })
export class SparklineHarness extends ComponentHarness {
  #find: () => SVGSVGElement[] = () => [
    ...pageDocument().querySelectorAll<SVGSVGElement>('svg.lt-sparkline'),
  ]
  #index = 0

  /** The sparkline in a body cell: `grid` is the grid name, `rowIndex` the 0-based data row. */
  static inCell<T extends SparklineHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    grid: string,
    rowIndex: number,
    columnId: string,
  ): T {
    const sparkline = new this(env)
    sparkline._scope = [role('grid', { name: grid }), role('img')]
    ;(sparkline as SparklineHarness).#find = () => {
      const root = byLabel('grid', grid)
      const headerRows = root.querySelectorAll(
        '[role="rowgroup"]:first-of-type [role="row"]',
      ).length
      return [
        ...root.querySelectorAll<SVGSVGElement>(
          `.lt-body [role="row"][aria-rowindex="${rowIndex + headerRows + 1}"] > [data-column-id="${CSS.escape(columnId)}"] svg[role="img"]`,
        ),
      ]
    }
    return sparkline
  }

  /** All sparklines on the page. Use `count()`, or `at(index)` for one of them. */
  static all<T extends SparklineHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
  ): T {
    return new this(env)
  }

  /** The sparkline at this index, in document order. */
  at(index: number): SparklineHarness {
    const one = new SparklineHarness(this._env, this._parentScope)
    one._scope = this._scope
    one.#find = this.#find
    one.#index = index
    return one
  }

  /** The number of sparklines. */
  override async count(): Promise<number> {
    return this.#find().length
  }

  /** The role of the SVG: `img`. */
  async role(): Promise<string | null> {
    return this.#svg().getAttribute('role')
  }

  /** The accessible name (`aria-label`): for example `Trend: minimum 1, maximum 9, last 5`. */
  async label(): Promise<string> {
    return this.#svg().getAttribute('aria-label') ?? ''
  }

  /** The marks that the sparkline draws. */
  async shape(): Promise<SparklineShape> {
    const svg = this.#svg()
    return {
      paths: svg.querySelectorAll('path').length,
      lines: svg.querySelectorAll('path.lt-sparkline-line').length,
      areas: svg.querySelectorAll('path.lt-sparkline-area').length,
      rects: [...svg.querySelectorAll('rect')].map(rect => Number(rect.getAttribute('y'))),
      dots: svg.querySelectorAll('circle').length,
    }
  }

  #svg(): SVGSVGElement {
    const svg = this.#find()[this.#index]
    if (svg === undefined) throw new Error(`${PREFIX} the sparkline ${this.#index} is not there.`)
    return svg
  }
}
