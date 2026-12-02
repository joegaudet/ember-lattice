# @ember-lattice/theme

The styles for the Lattice grid and list. They use the Joinery tokens, so all Joinery themes and the
dark mode of Joinery work with no more configuration. Part of
[Lattice](https://joegaudet.com/ember-lattice/). Not released yet.

## Load the CSS

Load the Joinery tokens and a Joinery theme first. Then load `lattice.css`:

```css
@import '@ember-joinery/ember/tokens.css';
@import '@ember-joinery/ember/themes/zinc.css';
@import '@ember-joinery/ember/joinery.css';
@import '@ember-lattice/theme/lattice.css';
```

- All rules are in the `lattice` cascade layer. The file declares the layer order
  `joinery, lattice`, so the Lattice rules come after the Joinery rules.
- All selectors are in `:where()`, so they have zero specificity. One class in your own CSS
  overrides a Lattice rule.
- The styles use logical properties (`inline`, `block`). `dir="rtl"` on the grid, on the list
  or on a parent element needs no more CSS.

## Tokens

Set a token on `.lt-grid`, on `.lt-list-root` or on a parent element, to change it. One rule
defines the tokens on the grid and on the list.

| Token                      | Default                                               |
| -------------------------- | ----------------------------------------------------- |
| `--lt-row-height`          | `32px` (the density presets change it)                |
| `--lt-header-height`       | `var(--lt-row-height)`                                |
| `--lt-cell-padding-inline` | `0.5rem`                                              |
| `--lt-font-size`           | `0.875rem`                                            |
| `--lt-bg`                  | `var(--background)`                                   |
| `--lt-fg`                  | `var(--foreground)`                                   |
| `--lt-header-bg`           | `var(--muted)`                                        |
| `--lt-header-fg`           | `--muted-foreground` with 30% `--foreground`          |
| `--lt-border-color`        | `var(--border)`                                       |
| `--lt-row-hover-bg`        | `--muted` with 40% `--background`                     |
| `--lt-row-selected-bg`     | `--primary` with 80% `--background`                   |
| `--lt-zebra-bg`            | `--muted` with 50% `--background`                     |
| `--lt-focus-ring`          | `--ring` with 35% `--foreground`                      |
| `--lt-pinned-shadow`       | a 1px border line and an 8px shadow on the inner edge |
| `--lt-range-bg`            | `--primary` at 8% (for cell ranges, M6)               |
| `--lt-range-border`        | `var(--primary)` (for cell ranges, M6)                |
| `--lt-resize-handle`       | `var(--primary)`                                      |
| `--lt-skeleton-bg`         | `--muted` with 10% `--foreground`                     |
| `--lt-failed-fg`           | `--destructive` with 25% `--foreground`               |
| `--lt-indent`              | `1rem` (the indent for each treegrid level)           |

All mixes use `color-mix(in oklch, …)`.

- `--lt-header-fg` is not `--muted-foreground`. That color on `--muted` gives less than 4.5:1 (4.39:1 in zinc) in the
  light Joinery themes. The mix gives 4.5:1 or more.
- `--lt-focus-ring` is not `--ring`. That color on `--background` gives approximately 2.6:1.
  The mix gives 3:1 or more.
- `--lt-failed-fg` is not `--destructive`. The mix gives 4.5:1 or more on the row (7.6:1 in
  light zinc, 9.0:1 in dark zinc).

The grid root rule is `:where(.lt-grid-root)`. It has `position: relative` and
`block-size: 100%`. The root needs a parent with a height. The `.lt-grid` inside it is a flex
column with `block-size: 100%`, and the scroller fills it.

The grid component sets the row position in pixels. Make sure that `--lt-row-height` and the
`@rowHeight` argument of the grid have the same value.

## Presets

Set the presets as data attributes on `.lt-grid`:

| Attribute                | Values                             | Result                                          |
| ------------------------ | ---------------------------------- | ----------------------------------------------- |
| `data-lt-density`        | `compact`, `normal`, `comfortable` | Rows of 28px, 32px or 40px.                     |
| `data-lt-borders`        | `none`, `rows`, `cells`            | No lines, lines between rows, or a full grid.   |
| `data-lt-zebra`          | (no value)                         | A background on every second row.               |
| `data-lt-preset="sheet"` | `sheet`                            | A1-style grid lines and numbers of equal width. |

The default is `normal` density and `rows` borders. The `board` styles come later in M3.

## Server rows

The grid DOM for server row models is in `docs/m2-grid-contract.md` section 7.

- A skeleton cell (`.lt-cell[data-loading]`, with no content) shows a bar in
  `--lt-skeleton-bg` with a slow shimmer. With `prefers-reduced-motion: reduce`, the bar does
  not move.
- A failed row (`.lt-row[data-failed]`) has text in `--lt-failed-fg`, a still bar in each cell
  and a 3px line on the inline start of the first cell.

## Treegrid

- `button.lt-group-toggle` shows a chevron. The chevron points to the inline end when the row
  has `aria-expanded="false"`, and down when it has `aria-expanded="true"`. The chevron is two
  borders in `currentColor`, so it shows in forced colors.
- The first cell (`aria-colindex="1"`) of a row with `aria-level` gets one `--lt-indent` of
  padding on the inline start for each level after level 1. The rules go to level 6.
- `span.lt-group-label` is semibold, and it shows an ellipsis when it is too long.

## List

The list DOM is in `docs/m3-list-board-contract.md` section 1. The theme styles the frame and
the item states. Your app styles the content of each item.

- `.lt-list-root`, `.lt-list` and `.lt-list-scroller` fill the container. Give the container a
  height, or the list cannot virtualize.
- `.lt-list-item` is absolute and as wide as the list. With lanes, the component sets the width
  and the inline start of each item.
- `data-lt-layout="rows"` puts a line under each item. `data-lt-layout="cards"` puts a 0.25rem
  gap around each card.
- A listbox option shows a background on hover. A selected item (`aria-selected="true"`) uses
  `--lt-row-selected-bg`. The focused item shows a ring in `--lt-focus-ring`, inside the item.
- `.lt-list-loading[data-edge="start"]` and `[data-edge="end"]` are on that edge of the root,
  over the list.

## Light, dark and forced colors

- Dark mode: add the Joinery `dark` class to a parent element, for example `<html>`. Joinery
  does not use `prefers-color-scheme`, so the grid does not use it either.
- Forced colors (for example, Windows high contrast): the focus ring, the selected row, the
  selected list item, the borders, the pinned edge, the resize handle, the skeleton bar and the
  group chevron use system colors.
- The text contrast is 4.5:1 or more in all presets, in light and in dark.

## Performance

Joinery and Formwright CSS can slow the layout of the grid. In the test app, the CSS of
Joinery and Formwright (about 1,400 rules, 36 of them with `:has()`) made each layout about 6
times slower than the Lattice CSS alone. The test was 250 viewport jumps on a loaded machine.
The layout took 1535 to 1765 ms with all the CSS, and 200 to 275 ms with only the Lattice
rules. This came from the Grid fix pass. An app that loads Joinery must measure this.

## Tests

The tests open `fixtures/grid.html` and `fixtures/list.html` in Chromium. The tests build the
package first:

```sh
pnpm --filter @ember-lattice/theme build
node --test packages/theme/tests-browser/*.test.mjs
```

The tests write screenshots to `tests-browser/out/`.
