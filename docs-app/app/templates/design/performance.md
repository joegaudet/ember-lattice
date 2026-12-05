# Performance

Lattice renders only the rows and the columns in view. The example has 100,000 rows and 30
columns. Scroll it: the DOM keeps about one screen of cells.

<Example @name="performance-100k" @title="100,000 rows, 30 columns" @fullWidth={{true}} />

## Measured results

All numbers below come from the ADRs and READMEs of the packages. The ADRs have the date
2026-12-01. Each number names its machine and its conditions. The machine often had other loads.
Thus compare the rows of one table with each other, not with other tables.

**Reactivity (ADR 0001).** Apple M4, Node 24.11.1, ember-source 7.3.1, development build, a
machine with no other load. To make the tags and read them all one time:

| Kind       | Tags       | Count     | Make   | Heap    | First read |
| ---------- | ---------- | --------- | ------ | ------- | ---------- |
| `@tracked` | 1 per cell | 1,000,000 | 720 ms | +570 MB | 1416 ms    |
| raw tag    | 1 per cell | 1,000,000 | 67 ms  | +308 MB | 327 ms     |
| raw tag    | 1 per row  | 100,000   | 7 ms   | +42 MB  | 17 ms      |

Thus Lattice uses raw Glimmer tags, and one tag for each row (`row.version`), not one for each
cell.

**Row recycling (ADR 0002).** Headless Chrome 158, the median of 5 runs. Four suite runs on a
machine with other loads. "Slots" reuse row elements. "Keyed" makes new elements for each row.

| Scenario                     | Slots (ms)          | Keyed (ms)            | Hybrid (ms)           |
| ---------------------------- | ------------------- | --------------------- | --------------------- |
| 50 viewport jumps (400 px)   | 83 / 99 / 170 / 180 | 645 / 665 / 891 / 937 | 147 / 167 / 219 / 306 |
| 200 single-row steps (32 px) | 43 / 43 / 73 / 112  | 188 / 262 / 336 / 451 | 55 / 59 / 102 / 146   |

Keyed rows are 5 to 8 times slower on viewport jumps. Lattice uses the hybrid. Cheap cells reuse
the slots. The grid keys full cells (components with state) by row ID.

**Live updates (ADR 0010).** In the test browser, the viewport row model applied 2,000 updates
in two seconds (1,000 a second). There were 0 dropped frames out of 121. This result passes the
live update gate of the plan.

**Sparklines (charts README).** 1,000 line sparklines of 20 points render in about 70 ms
(Chrome, Apple M4). The README gives no date for this number.

## The Joinery CSS note

The CSS of the page can slow the grid layout. In the test app, the Joinery and Formwright CSS
has about 1,400 rules, and 36 of them use `:has()`. This CSS made each grid layout about 6 times
slower than the Lattice CSS alone. The test was 250 viewport jumps on a machine with other loads
(theme README, risk S13 of the plan). With all the CSS, the test took 1535 to 1765 ms. With only
the Lattice rules, it took 200 to 275 ms.

- Load `joinery.css` only if your app uses the Joinery components.
- An app that loads it must measure the grid layout with it.
- This guide loads the Joinery styles for its previews. Thus the examples here are slower than in
  an app with the Lattice CSS alone.

## Gates

The plan sets these gates. The `bench` package measures them, and compares Lattice with AG Grid
Community on the same fixtures. CI compares ratios, not absolute times (ADR 0008).

| Gate                                                | Target                       | Status        |
| --------------------------------------------------- | ---------------------------- | ------------- |
| First render, 50k rows × 20 columns                 | < 100 ms after data is ready | no result yet |
| Scroll, 1M rows × 200 columns, 20 component columns | 60 fps, no task > 50 ms      | no result yet |
| Live updates, viewport model                        | 1,000 updates a second       | passes        |
| Sort 1M rows (worker)                               | < 500 ms                     | proposed      |
| Bundle, core + virtual + ember (gzip)               | < 60 KB                      | proposed      |

## Rules for fast grids

- Use plain cells with `@format` where you can. A plain cell is one text node.
- Mark a cell block or a cell component with no state as `@cellKind='cheap'`.
- Above about 1M rows, use a server row model.
- Add to `@features` only the features that you use.
