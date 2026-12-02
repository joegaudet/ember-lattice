// The layout rules of the grid DOM (docs/m2-grid-contract.md, section 2), for the tests and the
// demo. shortcut: a copy of the structural rules until @ember-lattice/theme ships them; then
// load the theme here and delete this file.
const GridStyles = <template>
  <style>
    @layer lattice {
      :where(.lt-grid) {
        --lt-row-height: 32px;
        display: block;
        position: relative;
        block-size: 400px;
        inline-size: 600px;
        font: 14px/1 sans-serif;
        color: CanvasText;
        background: Canvas;
      }
      :where(.lt-scroller) {
        overflow: auto;
        block-size: 100%;
        inline-size: 100%;
        scrollbar-width: none;
      }
      :where(.lt-sizer) {
        position: relative;
      }
      :where(.lt-header) {
        position: sticky;
        inset-block-start: 0;
        z-index: 3;
        background: Canvas;
      }
      :where(.lt-body) {
        position: relative;
        overflow: clip;
      }
      :where(.lt-row) {
        display: flex;
        block-size: var(--lt-row-height);
      }
      :where(.lt-body > .lt-row) {
        position: absolute;
        inset-block-start: 0;
        inset-inline-start: 0;
      }
      :where(.lt-cell, .lt-header-cell, .lt-spacer) {
        flex: none;
        box-sizing: border-box;
        overflow: hidden;
        white-space: nowrap;
        background: Canvas;
      }
      :where(.lt-header-cell) {
        position: relative;
      }
      :where(.lt-cell[data-pinned], .lt-header-cell[data-pinned]) {
        position: sticky;
        z-index: 1;
      }
      :where(.lt-resize-handle) {
        position: absolute;
        inset-block: 0;
        inset-inline-end: 0;
        inline-size: 6px;
        cursor: col-resize;
        touch-action: none;
      }
    }
  </style>
</template>

export default GridStyles
