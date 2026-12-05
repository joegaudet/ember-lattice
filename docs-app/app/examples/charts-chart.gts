import { LatticeChart } from '@ember-lattice/charts'
import { makeOrders } from './data/orders.ts'

const orders = makeOrders(6)

// @data gives the rows. c.Category gives the x-axis labels. Each c.Series gives one series, with
// its label and its color. To chart the rows of a grid, give the table of the grid to @table.
<template>
  <div class='demo'>
    <LatticeChart @data={{orders}} @type='bar' @label='Total by order' as |c|>
      <c.Category @column='customer' @label='Customer' />
      <c.Series @column='total' @label='Order total' @color='var(--chart-3)' />
    </LatticeChart>
  </div>
</template>
