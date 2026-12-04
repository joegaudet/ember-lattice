# M13 plan: safe copy, long drags, selection scope and the canvas renderer (1.1)

Date: 2026-12-04. Status: proposed. The maintainer must approve the plan and ADRs 0028 to 0033
before work starts.

This milestone adds six capabilities that a grid for big, server-backed collections needs. Each
one follows the Lattice rules in `CLAUDE.md`: the test comes first, the harnesses drive every
test, core and virtual import nothing from Joinery, and scroll and render never go through a
Switchyard machine.

## 1. Scope

| #   | Capability                               | Gap in 1.0                                                                                                                | ADR  |
| --- | ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- | ---- |
| 1   | A copy that cannot be wrong              | With `@rowModel`, a copy writes a blank line for each row that is not loaded. A copy has no size limit. Many ranges join. | 0028 |
| 2   | Scroll at the edge during a drag         | A drag of a range stops at the edge of the view, because the range grows only on `mouseover`.                             | 0029 |
| 3   | Select all rows that match, on a server  | Row selection is a map of row IDs. With a server row model, "all matching rows" cannot be selected.                       | 0030 |
| 4a  | Shift+click extends a range with a model | With `@rowModel`, a click ends the range, and Shift+click does not extend it (`lattice-grid.gts`, shortcut at the press). | 0031 |
| 4b  | Shift+click selects a row range          | Core has range selection (`isRowRangeSelectionEvent`), but it is opt-in, and it cannot cross rows that are not loaded.    | 0030 |
| 5   | A canvas renderer                        | Plan section 4.6 has a renderer seam, but no code has it. Only the DOM renderer exists.                                   | 0033 |
| 6   | Hooks for overlays and cell tones        | No hover hook, no cell bounds, no visible-range hook, no way to tint a cell from data that a canvas can also paint.       | 0032 |

Not in scope: a "select all N rows" banner component, canvas editors in the canvas layer
(section 6.5 uses a DOM overlay), a hosted demo server, and the external-filter parity gap.

## 2. Order

The items depend on each other in this order:

1. **Item 1 (copy).** It is a correctness fix. It can ship first as 1.0.1.
2. **Item 2 (edge scroll).** It is a small change in the ember layer. Item 4a uses it.
3. **Item 4a (range extend with a model).** It uses the row model API of item 1.
4. **The seam refactor (part of ADR 0032).** This is a pure refactor. The suite stays green.
5. **Item 6 (hooks).** It is built on the seam, so the hooks work for both renderers.
6. **Items 3 and 4b (selection scope).** These change the protocol and all three servers.
7. **Item 5 (canvas).** A spike with a bench gate comes first, then the package.

Each step ends with the full gate (section 9) and one commit.

## 3. Tracks

As in plan section 12.1, each track owns its files. No two tracks edit the same file at the same
time. `lattice-grid.gts` is in the Render track only. The other tracks add hooks through the
contract (`docs/m2-grid-contract.md` section 13) and wait for the Render track to wire them.

| Track     | Files                                                                              | Items       |
| --------- | ---------------------------------------------------------------------------------- | ----------- |
| Render    | `ember/src/grid/*`, `virtual/src/*`, `theme/src/*`                                 | 1, 2, 4a, 6 |
| Engine    | `core/src/features/row-selection-scope/*` (new), `core/src/i18n/locale-text.ts`    | 3, 4b       |
| Data      | `protocol/src/*`, `data/src/*`, `data-*/src/*`, `server/src/*`                     | 3, 4b       |
| Servers   | `ruby/lattice-grid/*`, `python/lattice-grid/*`                                     | 3           |
| Editing   | `state/src/*`, `ui/src/status-bar*`                                                | 3           |
| Canvas    | `canvas/*` (new package), `bench/*`                                                | 5           |
| Harnesses | `test-support/src/*`, `test-app/tests/test-support/*`                              | all         |
| Docs      | `docs-app/*`, `test-app/app/stories/*`, `docs/site/*`, the Workbench site worktree | all         |

## 4. Item 1: a copy that cannot be wrong (ADR 0028)

**What changes**

- Ctrl+C (`writeClipboard`) and the menu Copy (`copyText`) use one function, `planCopy`. The
  function gives either the blocks of text or a refusal.
- `planCopy` refuses for one of these reasons:
  - `notLoaded`: a row in a range is not loaded (`GridRowModel.rowAt` gives undefined).
  - `failed`: a row in a range failed to load (`GridRowModel.failedAt`).
  - `tooLarge`: the ranges have more cells than `@copyLimit`.
  - `manyRanges`: the ranges do not share the same rows or the same columns. Open question 9
    asks if this is the default or opt-in.
- A refusal does not write to the clipboard. The grid then:
  - announces the reason in the `grid.messages` live region, with locale text from ADR 0024;
  - calls `@onCopyRefused(reason)` when the app gives it.
- With `notLoaded`, the grid also asks the row model to load the rows of the range. A second copy
  after the load succeeds. The grid does not wait for the rows during a copy event, because
  the clipboard event is synchronous.
- The menu `copyText` returns `{ text } | { refused: reason }`. This is a type change in a public
  API, so the changeset is minor, and the guide shows the new shape.
- The two shortcuts in `cellsOf` and `writeClipboard` are removed.

**Tests first (red, then green)**

- `test-app/tests/editing/clipboard-test.gts`: one test for each reason, plus a test that a copy of
  loaded rows is the same as in 1.0. Each test ends with an axe audit.
- A test with the infinite row model and a slow source: copy, see the refusal, wait, copy again,
  and see the text.

**Harness**

- `GridHarness.copy(): Promise<{ text: string } | { refused: CopyRefusal }>`. It fires a real copy
  event and reads `clipboardData`.
- `GridHarness.liveMessage(): Promise<string>`, if it does not exist yet.
- Harness tests in `test-app/tests/test-support/grid-copy-test.gts`.

**Locale text:** `grid.copy.notLoaded`, `grid.copy.failed`, `grid.copy.tooLarge` and
`grid.copy.manyRanges`.

## 5. Item 2: scroll at the edge during a drag (ADR 0029)

**What changes**

- A new pure function in `@ember-lattice/virtual`: `edgeScrollDelta(pointer, box, insets, zone)`.
  It gives the scroll step on each axis for one frame. The step grows as the pointer moves past
  the edge. The insets are the sizes of the pinned rows, the pinned columns and the header, so
  the scroll starts at the edge of the area that moves.
- One drag helper in the ember layer, `startDragScroll(scroller, getPointer)`. It runs a
  `requestAnimationFrame` loop while a pointer drag is active. It does not use a Switchyard
  machine. It works in virtual space through the virtualizer, so scaled scroll (ADR 0003) stays
  correct. In RTL, the inline axis is logical (ADR 0004).
- Every pointer drag in the grid uses the helper: the cell range, the fill handle, the row drag and
  the column move. A column resize does not scroll.
- The range drag changes from `mouseover` to pointer capture plus a hit test by point. When the
  pointer is outside the cells, the range grows to the cell at the edge on that axis.

**Tests first**

- Vitest: `packages/virtual/tests/edge-scroll.test.ts` for the math, in LTR and RTL, with insets.
- `test-app/tests/editing/range-drag-scroll-test.gts`: a drag from row 2 to a point under the
  view. The grid scrolls, and the range reaches rows that were not rendered at the start.
- The same test with the fill handle and with a row drag.

**Harness:** `GridHarness.dragRange(from, to, { holdMs })`. The `to` value can be a cell or a point
outside the grid. Harness test in `test-app/tests/test-support/`.

## 6. Item 4a: Shift+click extends a range with a row model (ADR 0031)

**What changes**

- With `@rowModel`, a range keeps its anchor as a display index. Shift+click and Shift+arrows
  extend the range from the anchor, also across rows that are not loaded.
- The range is a range of indexes. A row that is not loaded has no ID, but it has an index.
- A copy of a range with rows that are not loaded gives the `notLoaded` refusal of item 1.
- A fill or a paste over rows that are not loaded is refused, as a paste is in 1.0.

**Tests first:** `test-app/tests/data/range-with-model-test.gts`: Shift+click across 500 rows of
an infinite model, then Shift+arrows, then a copy before and after the load.

## 7. Item 6: the renderer seam and the hooks (ADR 0032)

### 7.1 The seam refactor (no behavior change)

- A `GridRenderer` interface in `ember/src/grid/renderer.ts`:
  - `mount(host)` and `destroy()`;
  - `paint(range)`;
  - `hitTest(x, y)`, which gives a cell position, a header, a separator or null;
  - `cellBounds(position)`, which gives a `DOMRect` relative to the grid root, or null;
  - `focusCell(position)`.
- The DOM code in `lattice-grid.gts` moves behind the interface, as `DomRenderer`. The grid
  keeps the state, the keyboard and the ARIA. The renderer keeps the elements and the paint.
- This is a pure refactor. The full suite and the bench must stay the same. No new tests are
  necessary, but no test may change.

### 7.2 The hooks

Each hook uses the seam, so it gives the same result with the DOM renderer and the canvas
renderer.

- `@onCellHover(target)`: the target is `{ row, column, bounds }` or null. The grid calls it at
  most one time in each frame.
- `@onVisibleRangeChange(range)`: the range is the first and last row index and column index in
  view. The grid calls it in a microtask after a render, only when the range changes (the
  pattern of ADR 0017).
- `GridStateHandle.cellBounds(rowId, columnId)`: a `DOMRect` relative to the grid root, or null
  when the cell is not in view.
- `meta.lattice.cellTone(row, column)`: one of `accent`, `positive`, `caution`, `critical` and
  `muted`, or undefined. The theme maps each tone to a token (`--lt-tone-accent-bg` and others)
  on Joinery tokens. The DOM renderer sets `data-lt-tone` on the cell. The canvas renderer reads
  the same tokens. A tone never changes the cell text. When the tone has a meaning, the app also
  gives `cellDescription` (ADR 0026), so the meaning does not depend on color only.

**Tests first**

- `test-app/tests/grid/overlay-hooks-test.gts`: hover gives bounds that match the cell element;
  a scroll calls `@onVisibleRangeChange` one time; `cellBounds` of a cell out of view is null.
- `test-app/tests/grid/cell-tone-test.gts`: each tone in light, dark and forced colors, with
  axe contrast checks.

**Harness:** `GridHarness.hover(row, column)` and `CellHarness.tone()`.

## 8. Items 3 and 4b: the selection scope (ADR 0030)

### 8.1 Engine

- A new Lattice feature, `rowSelectionScope`, in `core/src/features/row-selection-scope/`. It is
  listed in `latticeFeatures.ts`. The ported `rowSelection` feature does not change, so
  `PORT_MAP.md` and the upstream diff stay the same.
- The state is one of:
  - `{ kind: 'ids' }`: the 1.0 behavior. `rowSelection` holds the IDs.
  - `{ kind: 'all', except: string[] }`: all rows that match the query, except these IDs.
- The feature adds `table.selectAllMatching()`, `table.getSelectionScope()` and
  `table.getSelectedCount(totalCount)`. A row that loads while the kind is `all` shows as
  selected, unless its ID is in `except`.
- A Shift+click row range across rows that are not loaded (item 4b) first asks the row model to
  load the range, with a limit. Above the limit, the range becomes `all` with a query of an
  index range, or the grid refuses and announces it. Open question 11 asks which.
- The grid sets `isRowRangeSelectionEvent` to Shift+click by default. An app can turn it off.
- A change of the query (sort does not count; filter, search and group do) clears an `all`
  selection and announces it. Open question 10 asks if this is right.

### 8.2 Protocol and servers

- `protocol`: a new type, `SelectionScope`:
  `{ ids: string[] } | { all: true; filter; search?; except: string[] }`. There is also a parser,
  `parseSelectionScope(input, allowList)`, with a new limit, `LIMITS.maxExcept`. The JSON Schema
  and the conformance suite get the new type.
- The scope is a value that the app sends with its own bulk action. The protocol does not add an
  endpoint.
- Each server gets one helper that turns a scope into a query of the matching keys:
  - Node `@ember-lattice/server`: `selectionQuery(scope, options)` gives a Kysely query.
  - Ruby `lattice-grid`: `Lattice::Grid::Selection.new(scope, allow:).apply(relation)` gives
    an ActiveRecord relation.
  - Python `lattice-grid`: `SelectionQuery(scope, ...)` gives a SQLAlchemy `Select`.
- All three pass the same new conformance cases.
- `data-ag-grid` maps the AG Grid server-side selection state (`selectAll` and `toggledNodes`)
  to and from a `SelectionScope`.

### 8.3 State and UI

- `@ember-lattice/state` adds the scope to the grid state. The schema version goes up by one, and
  `migrate.ts` moves 1.0 state with no change.
- The header checkbox has three states: none, some (`aria-checked="mixed"`) and all.
- The `StatusBar` shows the count from `getSelectedCount`, with locale text.

### 8.4 Tests first

- Vitest: the feature in `packages/core/tests/implementation/features/row-selection-scope/`.
- Vitest: `parseSelectionScope` and the conformance cases in `packages/protocol/tests/`.
- Node, RSpec and pytest: the conformance cases on each server.
- `test-app/tests/data/selection-scope-test.gts`: select all on a server model, clear 3 rows,
  scroll to new blocks, and read the scope.

**Harness:** `GridHarness.selectAll()`, `GridHarness.headerCheckboxState()` and
`StatusBarHarness.selectedCount()`.

## 9. Item 5: the canvas renderer (ADR 0033)

### 9.1 Spike S14 first

- A spike in `spikes/s14-canvas/` paints the bench fixture (1M rows × 200 columns, cheap cells)
  through the seam of section 7.1.
- Gate: 60 fps and no long task > 50 ms, as the DOM scroll gate. A second gate: the canvas must
  be at least 2× faster than the DOM renderer on the scroll gate. If it is not, the canvas work
  stops, and the ADR records the result.

### 9.2 The package

- A new package, `@ember-lattice/canvas`, loaded on demand. It depends on `core`, `virtual` and
  `ember` (for the seam types) only.
- `<LatticeGrid @renderer={{canvasRenderer}} />`. `LatticeSheet` takes the same arg.
- What the canvas paints: the text of cheap cells (`format`), the sheet formats as plain data,
  cell tones, the range and the active cell, the skeleton cells, the pinned areas and the
  header.
- What it does not paint: component cells (`meta.lattice.cell`). A column with a component cell
  makes the grid throw in dev mode when the renderer is canvas.
- The theme: the renderer reads the `--lt-*` tokens with `getComputedStyle`. It reads them again
  when the color scheme, the `data-theme` attribute or the loaded fonts change.
- Accessibility (plan section 4.9): the grid keeps `role="grid"`, `aria-rowcount` and
  `aria-colcount`. One real DOM row and cell hold the active cell, with `aria-rowindex`,
  `aria-colindex` and the text, and they move with the focus. Live announcements stay the
  same.
- Editing: the editor is a DOM overlay at `cellBounds`. The edit machine does not change.

### 9.3 Harnesses on canvas

The harnesses find cells by role. A canvas has no cell elements, so this is the hidden cost.

- `GridHarness` gets a renderer-neutral path. For a canvas grid, the harness reads cells through
  a test channel on the grid root (`data-lt-test-renderer="canvas"` and a typed read API for
  tests only). It clicks through `cellBounds`.
- The whole grid suite runs a second time with the canvas renderer, for the tests that use cheap
  cells only. A test that cannot run on canvas is marked with a reason.

## 10. Docs, stories and sites

Each item adds its docs in the same commit as its code. The site copy changes only when the
feature is built, so the sites never claim a feature that does not exist.

| Item | Guide pages                                                                              | Guide example and test             | Jig story                         |
| ---- | ---------------------------------------------------------------------------------------- | ---------------------------------- | --------------------------------- |
| 1    | `features/editing.md` (clipboard), `data/row-models.md`                                  | `editing-copy-guard` + test        | `editing/copy-guard.story.gts`    |
| 2    | `features/editing.md` (ranges), `features/rows.md` (row drag)                            | in `editing-cells` (update) + test | `editing/range-drag.story.gts`    |
| 4a   | `data/row-models.md`                                                                     | `data-infinite` (update) + test    | in `data/infinite.story.gts`      |
| 6    | `features/grid-ui.md` (overlays), `design/` page on tones                                | `ui-overlay-hooks`, `styles-tones` | `grid/overlay.story.gts`, `tones` |
| 3,4b | `features/rows.md`, `data/protocol.md`, `data/servers.md`, `features/state-and-views.md` | `data-select-all` + test           | `data/select-all.story.gts`       |
| 5    | `surfaces/grid.md`, `surfaces/sheet.md`, a new `design/renderers.md`                     | `surfaces-canvas` + test           | `grid/canvas.story.gts`           |

Also, for every item:

- Update `migrate/ag-grid.md` (feature map): `selectAll` server-side to `selectAllMatching`,
  `processCellForClipboard` to `@onCopyRefused`, and others.
- Update `migrate/parity-matrix.md`: add the test path for each related row. The external filter
  is still partial, so the count stays at 80 of 81.
- Run the generator of the reference pages, so `api-packages.json` has the new exports.
- Add the new components to the Marquetry catalog (`@ember-lattice/marquetry`) where a new arg is
  a catalog prop.
- Make sure that every guide example uses Joinery components and styles.

**The Lattice site (`docs/site/`)**

- `index.html`: a new feature card group, "Built for big data", with these cards:
  - safe copy;
  - select all on the server;
  - long drags;
  - the canvas renderer (after spike S14 passes).
- `llms.txt`: the same facts, in short lines.
- Run `pnpm site:build` and `pnpm site:check`.

**The Workbench site (joegaudet.com/ember-workbench)**

- The Lattice card: add one line for 1.1 ("canvas renderer and select all on the server").
- Do this after the 1.1 release, because the card links to npm versions.

## 11. The gate

Run each step with Node 24 (`volta run --node 24.11.1`):

- `pnpm build`
- `pnpm typecheck`
- `pnpm lint`
- `pnpm format:check`
- `pnpm test`
- `pnpm test:ember`
- `pnpm test:guide`
- `pnpm bench` (item 5 and the seam refactor)
- `bundle exec rspec` in `ruby/lattice-grid` and `pytest` in `python/lattice-grid` (items 3 and 4b)

Report the pass and fail counts, not only "pass".

## 12. Release

- Changesets: a patch changeset for item 1 if it ships alone as 1.0.1, then one minor changeset,
  `lattice-1-1.md`, for the fixed group.
- The gem and the wheel get version 1.1.0, because the servers change.
- Release with the one release command, as for 1.0 (the `oss-release` flow). Before the
  release, make sure that the command also bumps the gem and wheel versions.

- After the release, push the Workbench site branch with the new card line.
