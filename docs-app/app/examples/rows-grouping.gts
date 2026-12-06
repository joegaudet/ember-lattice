import { columnGroupingFeature, rowExpandingFeature } from '@ember-lattice/core'
import { arrayDataSource, ServerRowModel } from '@ember-lattice/data'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money, ORDER_ALLOW_LIST } from './data/orders.ts'

// The grouping is table state. The expanding feature keeps the open groups.
const features = { columnGroupingFeature, rowExpandingFeature }
const initialState = { grouping: ['region'] }

// The rows in memory, behind the same interface as a server. Each group row loads its rows
// when it opens, and shows the sums of its rows. The grid makes the model from its table.
const rows = ServerRowModel.forGrid({
  source: arrayDataSource(makeOrders(), ORDER_ALLOW_LIST),
  blockSize: 50,
  aggregate: [
    { column: 'total', fn: 'sum' },
    { column: 'items', fn: 'sum' },
  ],
})

<template>
  <div class='demo-frame'>
    <LatticeGrid
      @rowModel={{rows}}
      @features={{features}}
      @initialState={{initialState}}
      @label='Orders by region'
      as |g|
    >
      <g.Column @id='customer' @label='Customer' @size={{200}} />
      <g.Column @id='region' @label='Region' @size={{110}} />
      <g.Column @id='items' @label='Items' @size={{90}} />
      <g.Column @id='total' @label='Total' @size={{120}} @format={{money}} @align='end' />
    </LatticeGrid>
  </div>
</template>
