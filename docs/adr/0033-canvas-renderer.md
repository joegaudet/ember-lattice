# ADR 0033: The canvas renderer (spike S14)

Status: proposed, 2026-12-04. Plan: `docs/m13-plan.md` section 9.

## Context

Plan section 4.6 keeps a canvas renderer for after 1.0. For a big read-only grid or sheet, a
canvas can paint more cells in each frame than the DOM. It has costs: no component cells, a
separate path for accessibility, and harnesses that cannot find cells by role.

## Decision

1. Spike S14 paints the bench fixture (1M rows × 200 columns, cheap cells) through the seam of
   ADR 0032. The gate: 60 fps, no long task > 50 ms, and at least 2× faster than the DOM
   renderer on the same fixture. If the spike fails the gate, the work stops, and this ADR
   records the result.
2. A new package, `@ember-lattice/canvas`, loaded on demand: `@renderer={{canvasRenderer}}` on
   `LatticeGrid` and `LatticeSheet`.
3. It paints cheap cells, sheet formats, tones, ranges, the active cell, skeleton cells, pinned
   areas and headers. A component cell throws in dev mode.
4. It reads the `--lt-*` tokens with `getComputedStyle`, and reads them again when the color
   scheme, `data-theme` or the loaded fonts change.
5. Accessibility: the grid keeps its ARIA counts. One real row and cell hold the active cell and
   move with the focus.
6. Editing: the editor is a DOM overlay at `cellBounds`.
7. Harnesses: a test read channel on the grid root for the canvas renderer. The grid suite runs a
   second time on canvas for the tests with cheap cells.

## Consequences

- Apps choose the renderer for each grid. The default stays the DOM.
- The harness channel is a public test API, so it is versioned with the harnesses.
