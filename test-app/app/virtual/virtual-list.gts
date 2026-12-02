// A list for the `VirtualScroll` render test: the scroll element attaches to a `VirtualizerState`.
import { htmlSafe } from '@ember/template'
import type { TOC } from '@ember/component/template-only'
import { VirtualScroll } from '@ember-lattice/virtual'
import type { VirtualizerState } from '@ember-lattice/virtual'

export const ROW_H = 32
export const VIEW_H = 320

const sizerStyle = (totalSize: number) => htmlSafe(`position: relative; height: ${totalSize}px;`)
const rowStyle = (start: number) =>
  htmlSafe(
    `position: absolute; top: 0; inset-inline: 0; height: ${ROW_H}px; transform: translateY(${start}px);`,
  )
const scrollerStyle = htmlSafe(`height: ${VIEW_H}px; overflow: auto;`)

const VirtualList: TOC<{ Args: { state: VirtualizerState } }> = <template>
  <div
    class="vl-scroller"
    role="region"
    aria-label="Rows"
    tabindex="0"
    style={{scrollerStyle}}
    {{VirtualScroll @state}}
  >
    <div role="list" style={{sizerStyle @state.totalSize}}>
      {{#each @state.virtualItems key="key" as |item|}}
        <div role="listitem" data-index={{item.index}} style={{rowStyle item.start}}>
          Row
          {{item.index}}
        </div>
      {{/each}}
    </div>
  </div>
</template>

export default VirtualList
