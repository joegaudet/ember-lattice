# Installation

## Install the packages

Lattice needs ember-source 6.12 or later. The Ember packages are v2 add-ons. Install the engine,
the surfaces and the theme:

```bash
pnpm add @ember-lattice/core @ember-lattice/ember @ember-lattice/theme
pnpm add @ember-joinery/ember
```

Add more packages when you need them:

| Package                    | Use                                                                           |
| -------------------------- | ----------------------------------------------------------------------------- |
| `@ember-lattice/data`      | Row models from a server: infinite, cursor, server, viewport                  |
| `@ember-lattice/ui`        | Filters, menus, the side bar, the status bar and find                         |
| `@ember-lattice/editing`   | Cell editing, batch edit, undo, the clipboard, fill handle                    |
| `@ember-lattice/state`     | The grid state in the URL, in localStorage or on a server                     |
| `@ember-lattice/export`    | CSV, XLSX and PDF                                                             |
| `@ember-lattice/charts`    | Sparklines and charts                                                         |
| `@ember-lattice/protocol`  | The wire protocol, for a server in TypeScript                                 |
| `@ember-lattice/marquetry` | Marquetry catalog entries: a model streams a grid, a list, a board or a sheet |

## Load the styles

Lattice uses the Joinery tokens. Load the Joinery tokens and a Joinery theme first. Then load
`lattice.css`:

```css
@import '@ember-joinery/ember/tokens.css';
@import '@ember-joinery/ember/themes/zinc.css';
@import '@ember-joinery/ember/joinery.css';
@import '@ember-lattice/theme/lattice.css';
```

You can also import the files from your `app.ts`. All Lattice rules are in the `lattice` cascade
layer, after the `joinery` layer. All selectors are in `:where()`, so one class in your own CSS
overrides a Lattice rule. Read [Styles](/design/styles.md) for the tokens and the presets.

Load `joinery.css` only if your app uses the Joinery components. Its rules can make the grid
layout slower. Read [Performance](/design/performance.md).

## The first grid

A grid needs a table and a label. Make the table with `constructTable`. Give it the
`emberReactivityBindings()` feature, so that Ember tracks the table state. Then render
`LatticeGrid`:

<Example @name="start-first-grid" @title="The first grid" @fullWidth={{true}} />

Three rules apply to every grid:

1. **Give the grid a parent with a height.** The grid fills its parent. A parent with no height
   gives a grid with no height, and the grid cannot virtualize its rows.
2. **Give the grid a label.** `@label` is the accessible name of the grid.
3. **Give the table only the features that you use.** A table without a feature does not show
   that feature. The grid reads the features of the table.

## Testing

`@ember-lattice/test-support` has a harness for each surface. `GridHarness` finds a grid by its
label and reads it through the ARIA attributes. Install `@harnessed-ts/ember` for the `ember()`
driver and `@harnessed-ts/qunit` for `assert.harness`. Call `install(QUnit)` from
`@harnessed-ts/qunit` one time in `tests/test-helper.ts`. The guide's test of the first grid
(`docs-app/tests/examples/start-first-grid-test.gts`) is:

```ts
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'

const grid = GridHarness.named(ember(), 'Orders')
assert.strictEqual(await grid.rowCount(), 48)
await assert.harness(grid.cell(0, 'customer')).readsAs('Ada Lovelace')
```

## Next steps

- [The Grid surface](/surfaces/grid.md): sorting, pinning, selection and the keyboard.
- [Columns](/features/columns.md): column defs, header groups, sizes and order.
- [Row models](/data/row-models.md): data from a server.
