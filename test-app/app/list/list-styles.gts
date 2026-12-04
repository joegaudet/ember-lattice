// The layout rules of the list DOM (docs/prd/2026-12-01-m3-list-board-contract/index.html, sections 1 and 3), for the
// tests and the demo. shortcut: a copy of the structural rules until @ember-lattice/theme ships
// them; then load the theme here and delete this file.
const ListStyles = <template>
  <style>
    @layer lattice {
      :where(.lt-list-root) {
        position: relative;
        display: block;
        inline-size: 600px;
        font: 14px/1.2 sans-serif;
        color: CanvasText;
        background: Canvas;
      }
      :where(.lt-list) {
        display: block;
        block-size: 400px;
      }
      :where(.lt-list-scroller) {
        overflow: auto;
        block-size: 100%;
        inline-size: 100%;
        overflow-anchor: none;
      }
      :where(.lt-list-sizer) {
        position: relative;
        inline-size: 100%;
      }
      :where(.lt-list-item) {
        position: absolute;
        inset-block-start: 0;
        inset-inline-start: 0;
        inline-size: 100%;
        box-sizing: border-box;
      }
      :where(.lt-list-item[aria-selected="true"]) {
        background: var(--lt-row-selected-bg, Highlight);
        color: var(--lt-fg, HighlightText);
      }
      :where(.lt-list-item:focus-visible) {
        outline: 2px solid var(--lt-focus-ring, Highlight);
        outline-offset: -2px;
      }
      :where(.lt-list-loading) {
        position: absolute;
        inset-inline: 0;
        padding: 0.5rem;
        text-align: center;
        background: var(--lt-header-bg, Canvas);
        color: var(--lt-fg, CanvasText);
      }
      :where(.lt-list-loading[data-edge="start"]) {
        inset-block-start: 0;
      }
      :where(.lt-list-loading[data-edge="end"]) {
        inset-block-end: 0;
      }
    }
  </style>
</template>

export default ListStyles
