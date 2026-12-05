// Density: the presets of the Lattice theme give rows of 28 px (compact), 32 px (normal) or
// 40 px (comfortable). The grid has no `@rowHeight`, so it reads the row height from the theme.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, tick, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'

const rows = demoRows(100)
const columns = demoColumns(4)

type Density = 'compact' | 'normal' | 'comfortable'

const rowHeight = (root: HTMLElement) =>
  query(root, '.lt-body .lt-row[aria-rowindex="2"]').offsetHeight

export const story = {
  name: 'Lattice/Grid/Density',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    density: {
      type: 'select',
      label: 'Density',
      defaultValue: 'normal',
      options: ['compact', 'normal', 'comfortable'],
    },
  }),
  play: async ({ element, step }: PlayContext) => {
    const expected: Record<Density, number> = { compact: 28, normal: 32, comfortable: 40 }
    try {
      for (const density of ['compact', 'comfortable', 'normal'] as const) {
        await step(`the ${density} preset gives rows of ${expected[density]} px`, async () => {
          story.props.density = density
          await until(
            () =>
              query(element, '.lt-grid').getAttribute('data-lt-density') === density &&
              rowHeight(element) === expected[density],
            `rows of ${expected[density]} px`,
          )
        })
      }
    } finally {
      story.props.density = 'normal'
      await tick()
    }
  },
}

export const template = <template>
  <Surface
    @height="360px"
    @caption="Change the density in the controls. The row height follows the preset."
  >
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @density={{story.props.density}}
      as |g|
    >
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
