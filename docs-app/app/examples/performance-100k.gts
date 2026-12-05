import { LatticeGrid } from '@ember-lattice/ember'

interface Row {
  index: number
}

// 100,000 rows and 30 columns. Each value comes from the row and the column index, so the
// table keeps no value array. Only the rows and the columns in view are in the DOM.
const rows: Row[] = Array.from({ length: 100_000 }, (_, index) => ({ index }))
const rowId = (row: Row) => String(row.index)

const columns = Array.from({ length: 30 }, (_, col) => ({
  id: `c${col}`,
  label: `Column ${col}`,
  value: (row: Row) => (col === 0 ? row.index : `${row.index}:${col}`),
}))

<template>
  <div class='demo-frame demo-frame-tall'>
    <LatticeGrid @data={{rows}} @getRowId={{rowId}} @label='Big table' as |g|>
      {{! One declaration for each column. }}
      {{#each columns as |column|}}
        <g.Column
          @id={{column.id}}
          @label={{column.label}}
          @value={{column.value}}
          @size={{110}}
          @sortable={{true}}
          @sortFn='basic'
        />
      {{/each}}
    </LatticeGrid>
  </div>
</template>
