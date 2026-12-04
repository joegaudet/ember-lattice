# Styles

`@ember-lattice/theme` styles the grid and the list with the Joinery tokens. Thus all Joinery
themes, styles and the dark mode work with no more configuration. Each example in this guide has
switchers above it. Use them to see the example in a different Joinery style, base colour,
radius, dark mode or RTL.

## Presets

Set the presets as data attributes on `.lt-grid`. `LatticeGrid` puts the attributes that you give
it on `.lt-grid`. The grid takes the density as `@density`, because the density also changes the
row height that the grid uses.

<Example @name="styles-presets" @title="Density, borders and zebra" @fullWidth={{true}} />

| Attribute                | Values                             | Result                                          |
| ------------------------ | ---------------------------------- | ----------------------------------------------- |
| `data-lt-density`        | `compact`, `normal`, `comfortable` | Rows of 28px, 32px or 40px.                     |
| `data-lt-borders`        | `none`, `rows`, `cells`            | No lines, lines between rows, or a full grid.   |
| `data-lt-zebra`          | (no value)                         | A background on every second row.               |
| `data-lt-preset="sheet"` | `sheet`                            | A1-style grid lines and numbers of equal width. |

## Tokens

Set a token on `.lt-grid`, on `.lt-list-root` or on a parent element:

| Token                      | Default                                  |
| -------------------------- | ---------------------------------------- |
| `--lt-row-height`          | `32px` (the density presets change it)   |
| `--lt-header-height`       | `var(--lt-row-height)`                   |
| `--lt-cell-padding-inline` | `0.5rem`                                 |
| `--lt-font-size`           | `0.875rem`                               |
| `--lt-bg`, `--lt-fg`       | `var(--background)`, `var(--foreground)` |
| `--lt-header-bg`           | `var(--muted)`                           |
| `--lt-border-color`        | `var(--border)`                          |
| `--lt-row-selected-bg`     | `--primary` with 80% `--background`      |
| `--lt-focus-ring`          | `--ring` with 35% `--foreground`         |
| `--lt-range-bg`            | `--primary` at 8%                        |
| `--lt-pinned-shadow`       | a line and a shadow on the inner edge    |

Some tokens mix two Joinery colours. Thus the text and the focus ring meet the WCAG contrast
ratios in the light Joinery themes. The README of `@ember-lattice/theme` lists all tokens and
the reasons.

## Dark mode

Add the Joinery `dark` class to a parent element, for example `<html>`. Joinery does not use
`prefers-color-scheme`, so the grid does not use it either.

## Right to left

The styles use logical properties (`inline`, `block`). Put `dir="rtl"` on the grid or on a parent
element. Pinned columns, the arrow keys and the board lanes follow the direction.

## Forced colors

In forced colors (for example, Windows high contrast), the styles use system colors. The system
colors apply to the focus ring, selected row, borders, pinned edge, resize handle and group
chevron.

## Your own CSS

All Lattice rules are in the `lattice` cascade layer, after `joinery`. All selectors are in
`:where()`, so they have zero specificity. One class in your own CSS overrides a Lattice rule.
