// Plain colors for the UI chrome in the tests and the demo, so axe can check the contrast.
// shortcut: a stand-in until @ember-lattice/theme styles the `.lt-*` UI classes; then load the
// theme here and delete this file.
const UiStyles = <template>
  <style>
    @layer lattice {
      :where(
        .lt-status-bar,
        .lt-header-cell,
        .lt-column-menu,
        .lt-columns-panel,
        .lt-toolbar,
        .lt-find,
        .lt-advanced-filter,
        .lt-filter,
        .lt-side-bar,
        .lt-menu,
        .lt-filter-popover
      ) {
        font: 14px/1.4 sans-serif;
        color: CanvasText;
        background: Canvas;
      }
      :where(.lt-columns-item[aria-level="2"]) {
        padding-inline-start: 1rem;
      }
    }
  </style>
</template>

export default UiStyles
