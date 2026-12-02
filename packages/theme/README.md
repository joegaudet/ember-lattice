# @ember-lattice/theme

The styles for the Lattice grid. They use the Joinery tokens, so all Joinery themes and the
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
- The styles use logical properties (`inline`, `block`). `dir="rtl"` on the grid or on a
  parent element needs no more CSS.

## Tokens

Set a token on `.lt-grid`, or on a parent element, to change it.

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

All mixes use `color-mix(in oklch, …)`.

- `--lt-header-fg` is not `--muted-foreground`. That color on `--muted` gives less than 4.5:1 (4.39:1 in zinc) in the
  light Joinery themes. The mix gives 4.5:1 or more.
- `--lt-focus-ring` is not `--ring`. That color on `--background` gives approximately 2.6:1.
  The mix gives 3:1 or more.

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

The default is `normal` density and `rows` borders. The `list` and `board` presets come in M3.

## Light, dark and forced colors

- Dark mode: add the Joinery `dark` class to a parent element, for example `<html>`. Joinery
  does not use `prefers-color-scheme`, so the grid does not use it either.
- Forced colors (for example, Windows high contrast): the focus ring, the selected row, the
  borders, the pinned edge and the resize handle use system colors.
- The text contrast is 4.5:1 or more in all presets, in light and in dark.

## Tests

The tests open `fixtures/grid.html` in Chromium. Build the package first:

```sh
pnpm --filter @ember-lattice/theme build
node --test packages/theme/tests-browser/*.test.mjs
```

The tests write screenshots to `tests-browser/out/`.
