// Sheet tabs on the Sheet surface: a click on a tab shows its sheet, and the add button makes
// a new sheet.
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import SheetDemo from './sheet-demo.gts'

export const story = {
  name: 'Lattice/Sheet/Sheet tabs',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Budget' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const tabs = () => [...element.querySelectorAll<HTMLElement>('[role="tab"]')]
    const selected = () =>
      element.querySelector('[role="tab"][aria-selected="true"]')?.textContent?.trim()
    await step('a click on the Data tab shows the Data sheet', async () => {
      await until(() => tabs().length === 2, 'two tabs')
      await click(tabs()[1]!)
      await until(
        () =>
          selected() === 'Data' &&
          element.querySelector('.lt-body .lt-row[data-row-id="q1"]') !== null,
        'the Data sheet',
      )
    })
    await step('the add button makes Sheet3 and selects it', async () => {
      await click(query(element, '.lt-sheet-add'))
      await until(() => tabs().length === 3 && selected() === 'Sheet3', 'the new sheet')
    })
  },
}

export const template = <template>
  <SheetDemo
    @label={{story.props.label}}
    @caption="Click a tab to show its sheet, or + to add a sheet."
  />
</template>
