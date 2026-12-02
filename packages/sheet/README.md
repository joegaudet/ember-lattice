# @ember-lattice/sheet

The Lattice spreadsheet model: sparse cells, references by ID, formats, merges, conditional
formats, data validation, notes and named ranges. This package has the model only. The `Sheet`
surface comes later.

Part of [Lattice](https://joegaudet.com/ember-lattice/). Not released yet.

## Use

```ts
import { Workbook } from '@ember-lattice/sheet'

const book = new Workbook(engine, { locale: 'en-US' })
await book.load(doc)
await book.setInput('s1', 'r1', 'c2', '=A1*2') // stored as '={{c1,r1}}*2'
book.sheet('s1').cell('r1', 'c2')?.computed // tracked: a change re-renders only this cell
book.display('s1', 'r1', 'c2') // { text, color } with the cell's number format
```

- `apply(ops)` changes the model at once, then sets the computed values from the engine.
- `setInput` checks data validation. When the value is not valid, the cell keeps its value and
  the result has the note to show.
- `conditionalFormat` gives the style, the color scale fill and the data bar of a cell.
  Formula rules go through `engine.evaluate`.
- `find` and `replace` work on the shown text, and with `formulas: true` on the A1 formula text.
  They never touch the stored ID form.
- `formatValue(value, code, locale)` formats with an Excel format code, for example
  `#,##0.00`, `0%`, `yyyy-mm-dd`, `[Red]` and sections split by `;`.

## Tests

```sh
volta run --node 24.11.1 npx vitest run packages/sheet
```

The tests use a fake engine. `@ember-lattice/formula` must be built first.
