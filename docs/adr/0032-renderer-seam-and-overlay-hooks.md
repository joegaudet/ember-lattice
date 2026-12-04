# ADR 0032: The renderer seam and the overlay hooks

Status: proposed, 2026-12-04. Plan: `docs/m13-plan.md` section 7.

## Context

Plan section 4.6 names a renderer seam with `mount`, `paint(range)`, `hitTest(x, y)` and
`focusCell`. The code does not have it: the DOM render is inside `lattice-grid.gts`. Apps also
need to put their own popovers and marks on cells. For this, they need the hovered cell, the
bounds of a cell and the visible range. They also need a way to tint a cell from data. These
hooks must give the same result when a canvas renderer comes (ADR 0033).

## Decision

1. A `GridRenderer` interface: `mount`, `destroy`, `paint(range)`, `hitTest(x, y)`,
   `cellBounds(position)` and `focusCell(position)`. The DOM code moves behind it as
   `DomRenderer`, as a pure refactor. No test changes.
2. `@onCellHover({ row, column, bounds } | null)`, at most one call in each frame.
3. `@onVisibleRangeChange({ rowStart, rowEnd, columnStart, columnEnd })`, in a microtask after a
   render, only on a change (the pattern of ADR 0017).
4. `GridStateHandle.cellBounds(rowId, columnId)`: a `DOMRect` relative to the grid root, or null.
5. `meta.lattice.cellTone(row, column)`: `accent`, `positive`, `caution`, `critical` or `muted`.
   The theme maps each tone to `--lt-tone-*` tokens. The DOM sets `data-lt-tone`. A canvas reads
   the same tokens. A tone with a meaning also needs `cellDescription` (ADR 0026), so the
   meaning does not depend on color only.

## Consequences

- The hooks use the seam, so they work with every renderer.
- A tone is a fixed set of tokens, not a free class name, because a canvas cannot paint a class.
