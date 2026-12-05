import { ColumnSparkline, LineSparkline } from '@ember-lattice/charts'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders()
const orderId = (order: Order) => String(order.id)

<template>
  <div class='demo-frame'>
    <LatticeGrid @data={{orders}} @getRowId={{orderId}} @label='Sales trends' as |g|>
      <g.Column @id='customer' @label='Customer' @size={{180}} />
      {{! A sparkline keeps no state, so a cheap cell is correct. }}
      <g.Column
        @id='trend'
        @label='Trend'
        @size={{140}}
        @cell={{LineSparkline}}
        @cellKind='cheap'
      />
      <g.Column
        @id='days'
        @label='Days'
        @field='trend'
        @size={{140}}
        @cell={{ColumnSparkline}}
        @cellKind='cheap'
      />
    </LatticeGrid>
  </div>
</template>
