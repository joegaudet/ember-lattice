// Formula edit on the Sheet surface: a typed formula in A4 reads A3, and an edit of A3 in the
// formula bar updates A4.
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, keyOn, query, until } from '../play.ts'
import SheetDemo, { sheetCell, sheetText } from './sheet-demo.gts'

export const story = {
  name: 'Lattice/Sheet/Formula edit',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Budget' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const a4 = () => sheetText(element, 'r4', 'c1')
    await step('a typed formula =A3+1 in A4 shows 51', async () => {
      await until(() => sheetCell(element, 'r4', 'c1') !== null, 'the sheet shows')
      const target = query(element, '.lt-body .lt-row[data-row-id="r4"] > [data-column-id="c1"]')
      target.focus()
      await keyOn(target, 'Enter')
      await until(() => element.querySelector('.lt-overlay .lt-sheet-input') !== null, 'editor')
      const input = query<HTMLInputElement>(element, '.lt-overlay .lt-sheet-input')
      await fillIn(input, '=A3+1')
      await keyOn(input, 'Enter')
      await until(() => a4() === '51', 'A4 shows 51')
    })
    await step('a new value for A3 in the formula bar updates A4', async () => {
      const a3 = query(element, '.lt-body .lt-row[data-row-id="r3"] > [data-column-id="c1"]')
      a3.focus()
      await until(() => query(element, '.lt-sheet-address').textContent?.trim() === 'A3', 'A3')
      const bar = query<HTMLInputElement>(element, '.lt-sheet-formula')
      await fillIn(bar, '60')
      await keyOn(bar, 'Enter')
      await until(() => a4() === '61', 'A4 shows 61')
    })
  },
}

export const template = <template>
  <SheetDemo
    @label={{story.props.label}}
    @caption="Type a formula in a cell, or in the formula bar. The cells that read it update."
  />
</template>
