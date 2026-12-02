# @ember-lattice/charts

Sparklines and integrated charts for Lattice, through the Joinery chart add-on.

Part of [Lattice](https://joegaudet.com/ember-lattice/). Not released yet.

## Sparklines

`LineSparkline`, `AreaSparkline`, `ColumnSparkline` and `BarSparkline` are full cells for
`LatticeGrid`. The cell value must be an array of numbers. The cell ignores the other items.

```ts
import { LineSparkline } from '@ember-lattice/charts'

const column = {
  id: 'trend',
  header: 'Trend',
  accessorKey: 'trend',
  meta: { lattice: { cell: LineSparkline, cellKind: 'cheap' } },
}
```

- Each sparkline is an SVG with `role="img"`. Its `aria-label` tells the minimum, the maximum and
  the last value, for example `Trend: minimum 1, maximum 9, last 5`.
- A sparkline keeps no state, so `cellKind: 'cheap'` is correct.
- A column or a bar starts at the zero line. A negative value goes down (a column) or to the
  left (a bar).
- The color is `--chart-1`.
- 1,000 line sparklines of 20 points render in about 70 ms (Chrome, Apple M4).

`Sparkline` is the base component. It takes `@value` and `@type`.

## LatticeChart

`LatticeChart` draws the rows of a table with `@ember-joinery/chart`.

```gts
import { LatticeChart } from '@ember-lattice/charts'

<template>
  <LatticeChart
    @table={{table}}
    @columns={{array 'sales' 'cost'}}
    @type='line'
    @label='Sales by month'
  />
</template>
```

| Argument    | Effect                                                                    |
| ----------- | ------------------------------------------------------------------------- |
| `@table`    | The table. The chart follows its current rows: sort, filter and group.    |
| `@columns`  | The ids of the number columns. Each column is one series.                 |
| `@type`     | `line`, `area` or `bar`.                                                  |
| `@label`    | The caption and the SVG title. It is necessary for accessibility.         |
| `@category` | The column of the x-axis labels. Default: the first other visible column. |
| `@rowIds`   | A selected range: only these rows, in table order.                        |
