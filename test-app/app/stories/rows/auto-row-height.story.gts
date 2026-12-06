// LatticeGrid: auto row height (`@rowHeight="auto"`). Each row has the height of its content:
// the cells of the odd rows are 64px high, the cells of the even rows 20px.
import Component from '@glimmer/component'
import { htmlSafe } from '@ember/template'
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import type { LatticeCellSignature } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { demoRowId, demoRows, valueIn } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expect, row } from './dom.ts'

class TallCell extends Component<LatticeCellSignature> {
  get style() {
    return htmlSafe(`display: block; block-size: ${this.args.row.index % 2 ? 64 : 20}px`)
  }
  <template>
    <span class="tall" style={{this.style}}>Row {{@row.index}}</span>
  </template>
}

const rows = demoRows(20)

const MeasuredRows: TOC<{ Args: { label: string } }> = <template>
  <LatticeGrid @data={{rows}} @getRowId={{demoRowId}} @label={{@label}} @rowHeight="auto" as |g|>
    <g.Column @id="c0" @label="Column 0" @value={{valueIn 0}} @size={{100}} />
    <g.Column @id="c1" @label="Column 1" @value={{valueIn 1}} @size={{100}} @cell={{TallCell}} />
  </LatticeGrid>
</template>

export const story = {
  name: 'Lattice/Grid/Rows/Auto row height',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const height = (aria: number) => query(element, row(aria)).offsetHeight
    await step('each row has the height of its content', async () => {
      await until(() => element.querySelector(row(4)) !== null && height(3) >= 64, 'a tall odd row')
      expect(height(2) < 64, `an even row is short (${height(2)})`)
      const scroller = query(element, '.lt-scroller')
      const scale = scroller.getBoundingClientRect().height / scroller.offsetHeight
      const top = (aria: number) => query(element, row(aria)).getBoundingClientRect().top / scale
      await until(() => Math.abs(top(4) - top(3) - height(3)) < 1, 'the next row after it')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Auto row height"
    @caption="The grid measures each row. A tall cell makes a tall row."
  >
    <MeasuredRows @label={{story.props.label}} />
  </Surface>
</template>
