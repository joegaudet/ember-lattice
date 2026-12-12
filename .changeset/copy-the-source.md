---
'ember-lattice': minor
---

The `ember-lattice` CLI copies the source of the Lattice components into your Ember app, as the
`add` command of shadcn/ui does: `npx ember-lattice add grid`. The components are the Grid, the
List, the Board, the Timeline and the Sheet, the grid UI of `@ember-lattice/ui`, editing, the
charts and the column types. `list` shows them. `add` again updates a copy that you did not
change, and `--dry-run`, `--diff` and `--view` show the changes first. The old `add <preset>`
stub copied nothing.
