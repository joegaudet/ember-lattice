---
'@ember-lattice/ember': minor
'@ember-lattice/core': minor
'@ember-lattice/theme': minor
---

`LatticeBoard` gets swimlanes, a second dimension of lanes (ADR 0034).

- `@swimlanes`, `@swimlaneOf` and `@swimlaneLabel` put the cards in one row for each swimlane,
  with one cell for each lane. A row is a group with a heading. A cell is a lane listbox.
- `@onMove` gets two more arguments: `toSwimlane` and `fromSwimlane`.
- A drag can drop a card in any cell. With the keyboard, ArrowDown at the end of a cell goes to
  the next swimlane, and ArrowUp at the start goes to the previous swimlane.
- The locale text gets `board.cell`: the name of a cell listbox and the place in the messages.
- The theme styles the swimlane rows. A board with no `@swimlanes` has the same DOM as before.
