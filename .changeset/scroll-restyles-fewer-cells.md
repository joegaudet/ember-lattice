---
'@ember-lattice/ember': patch
'@ember-lattice/theme': patch
---

A scroll restyles fewer elements. The theme wrapped the text of a measured row
(`@rowHeight="auto"`) by a rule on the `style` attribute of the row. The grid writes that attribute
on each scroll, so the browser restyled each cell of each row on each scroll. The grid now sets
`data-measured` on a measured row, and the theme selects the row by that attribute. A `<:cell>`
block of the template form keeps the anchor element of its slot, so a scroll adds no anchor
element. A full cell still renders its block again for a new row. Update `@ember-lattice/theme` and
`@ember-lattice/ember` together: the new theme needs `data-measured` from the grid.
