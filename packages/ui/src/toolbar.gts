// The toolbar: the quick filter, a density switch (a Joinery radio group, each radio with the
// Joinery button look) and a block for an export button. The density goes on the grid as `data-lt-density`: the Grid watches it and
// reads the new row height.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { RadioGroup } from '@ember-joinery/primitives/radio-group'
import { asButton } from '@ember-joinery/ember/components/button'
import { QuickFilter } from './quick-filter.gts'
import { localeOf } from './locale.ts'
import type { LocaleArgs } from './locale.ts'
import type { UiTable } from './types.ts'

export type Density = 'compact' | 'normal' | 'comfortable'

const DENSITIES = [
  { value: 'compact', key: 'ui.toolbar.densityCompact' },
  { value: 'normal', key: 'ui.toolbar.densityNormal' },
  { value: 'comfortable', key: 'ui.toolbar.densityComfortable' },
] as const

export interface ToolbarSignature {
  Element: HTMLDivElement
  Args: LocaleArgs & {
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
  get densities() {
    return DENSITIES.map(d => ({
      ...d,
      variant: d.value === this.density ? ('secondary' as const) : ('ghost' as const),
    }))
  }

  get l() {
    return localeOf(this, this.args.localeText, this.args.locale)
  }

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
    <div class='lt-toolbar' role='toolbar' aria-label={{this.l.t 'ui.toolbar.label'}} ...attributes>
      <QuickFilter @table={{@table}} @localeText={{@localeText}} @locale={{@locale}} />
      <RadioGroup
        class='lt-density'
        aria-label={{this.l.t 'ui.toolbar.density'}}
        @value={{this.density}}
        @onValueChange={{this.setDensity}}
        @orientation='horizontal'
        as |group|
      >
        {{#each this.densities key='value' as |d|}}
          <group.Item
            @value={{d.value}}
            data-density={{d.value}}
            {{asButton variant=d.variant size='sm'}}
          >{{this.l.t d.key}}</group.Item>
        {{/each}}
      </RadioGroup>
      {{yield to='export'}}
    </div>
  </template>
}
