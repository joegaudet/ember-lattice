# Accessibility

Lattice follows the WAI-ARIA Authoring Practices. Every test of Lattice, and every example
test of this guide, ends in an axe audit.

## Grid

The grid has one tab stop: the active cell. Tab moves the focus into the grid and out of it.

<Example @name="a11y-keyboard" @title="The grid keyboard" @fullWidth={{true}} />

| Key                 | Action                                                |
| ------------------- | ----------------------------------------------------- |
| Arrow keys          | Move the active cell. In RTL, Left and Right swap.    |
| Home, End           | Go to the first or the last cell in the row.          |
| Ctrl+Home, Ctrl+End | Go to the first or the last cell in the grid.         |
| PageUp, PageDown    | Move by the number of rows in view.                   |
| Enter               | Call `@onCellActivate`. On a sortable header, sort.   |
| F2                  | On a header, go to the header slot (the column menu). |
| Space               | Toggle the row selection (with selection).            |
| Shift+Space         | Select the row (with selection).                      |
| Ctrl+A              | Select all rows (with multi-select).                  |

With editing, more keys apply. Read [Editing](/features/editing.md).

ARIA of the grid:

- `role="grid"`, or `role="treegrid"` with groups. `aria-label` is `@label`.
- `aria-rowcount` and `aria-colcount` give the full size, also for a virtual grid of 1M rows.
  Each rendered row has `aria-rowindex`, and each cell has `aria-colindex`. The count is `-1`
  when the row model does not know it.
- `aria-sort` on the headers. `aria-selected` on selected rows, and on cells in a range.
- `aria-level` and `aria-expanded` on group rows.
- A skeleton row has `aria-busy="true"`.
- The active row stays in the DOM when it scrolls out of the view, so the focus stays.
- The editor renders outside `role="grid"`, in an overlay over the cell.
- A live region announces the count of rows after a filter, and the result of each save.

## List

| Role      | Keys                                                                             |
| --------- | -------------------------------------------------------------------------------- |
| `list`    | None of its own. Each item holds its own focusable content.                      |
| `feed`    | PageDown and PageUp go to the next or the previous article.                      |
| `listbox` | ArrowUp, ArrowDown, Home, End, Space to select, Shift+arrows, Ctrl+A, typeahead. |

Each item has `aria-posinset` and `aria-setsize`. While a load runs, the list has
`aria-busy="true"` and a status row with `role="status"`.

## Board

The board follows the APG advice for drag and drop. Each lane is a `group`, labelled by its
title, with a `listbox` of cards.

| Key                   | Action                                                     |
| --------------------- | ---------------------------------------------------------- |
| Space                 | Pick up the focused card, or drop it.                      |
| ArrowUp, ArrowDown    | Move the card in its lane.                                 |
| ArrowRight, ArrowLeft | Move the card to the next or the previous lane. RTL swaps. |
| Enter                 | Drop the card.                                             |
| Escape                | Cancel the move.                                           |

An assertive live region announces each step.

## Not done yet

- Screen reader runs with NVDA and VoiceOver on a fixed script (plan, section 4.9).
- A check of the pinned layout in Safari on a real device. CI checks it in Chromium, Firefox and
  WebKit (`scripts/browser-checks.mjs`).
