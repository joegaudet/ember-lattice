// The toolbar: the quick filter, a density switch (a Joinery radio group) and a block for an
// export button. The density goes on the grid as `data-lt-density`: the Grid watches it and
// reads the new row height.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { RadioGroup } from '@ember-joinery/primitives/radio-group'
import { QuickFilter } from './quick-filter.gts'
import type { UiTable } from './types.ts'

export type Density = 'compact' | 'normal' | 'comfortable'

const DENSITIES: ReadonlyArray<{ value: Density; label: string }> = [
  { value: 'compact', label: 'Compact' },
  { value: 'normal', label: 'Normal' },
  { value: 'comfortable', label: 'Comfortable' },
]

export interface ToolbarSignature {
  Element: HTMLDivElement
  Args: {
    table: UiTable
    /** The grid root (`div.lt-grid-root`), or a function that gives it. */
    grid?: Element | (() => Element | null | undefined) | null
    /** Called with the new density. */
    onDensityChange?: (density: Density) => void
  }
  Blocks: { export: [] }
}

export class Toolbar extends Component<ToolbarSignature> {
  @tracked density: Density = 'normal'
  densities = DENSITIES

  private get gridElement(): Element | null | undefined {
    const grid = this.args.grid
    const root = grid instanceof Element ? grid : grid?.()
    return root?.querySelector('.lt-grid') ?? root
  }

  setDensity = (value: string) => {
    this.density = value as Density
    this.gridElement?.setAttribute('data-lt-density', value)
    this.args.onDensityChange?.(this.density)
  }

  <template>
    <div class='lt-toolbar' role='toolbar' aria-label='Grid tools' ...attributes>
      <QuickFilter @table={{@table}} />
      <RadioGroup
        class='lt-density'
        aria-label='Density'
        @value={{this.density}}
        @onValueChange={{this.setDensity}}
        @orientation='horizontal'
        as |group|
      >
        {{#each this.densities as |d|}}
          <group.Item @value={{d.value}} data-density={{d.value}}>{{d.label}}</group.Item>
        {{/each}}
      </RadioGroup>
      {{yield to='export'}}
    </div>
  </template>
}
