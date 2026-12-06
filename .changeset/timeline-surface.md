---
'@ember-lattice/ember': minor
'@ember-lattice/core': minor
'@ember-lattice/theme': minor
---

`LatticeTimeline`, a new surface (ADR 0031): one row for each item, with a bar on a number axis.

- The rows of one group are together, under a group row.
- `after` draws a link from the end of each blocker to the start of the item.
- `range` draws a range line under the bar, and `@band` draws a span in a foot row, with marks.
- The rows are virtual, and the ticks of the axis are on the horizontal virtualizer.
- One tab stop. The arrow keys, PageUp, PageDown, Home and End move between the bars. Enter,
  Space and a click call `@onSelect`.
- The locale text gets `timeline.items`, `timeline.axis`, `timeline.bar` and `timeline.span`.
- The theme styles the timeline. The app styles the tones of the bars with `data-tone`.
