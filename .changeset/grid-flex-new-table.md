---
'@ember-lattice/ember': patch
---

`LatticeGrid` runs the flex pass for a new `@table` when the grid width does not change. Before
this fix, a `flex` column of the new table kept its `size` and did not fill the grid. A resize or
an auto-size takes a flex column out of flex only in its own table.
