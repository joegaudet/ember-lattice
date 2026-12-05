import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders()
const orderId = (order: Order) => String(order.id)

<template>
  <div class='demo'>
    <p>Click a cell, or Tab to the grid. Then use the arrow keys, Home, End, PageUp and PageDown.</p>
    <div class='demo-frame'>
      <LatticeGrid @data={{orders}} @getRowId={{orderId}} @label='Orders' as |g|>
        <g.Column @id='id' @label='Order' @size={{80}} />
        <g.Column @id='customer' @label='Customer' @size={{180}} />
        <g.Column @id='region' @label='Region' @size={{110}} />
        <g.Column @id='total' @label='Total' @size={{110}} @format={{money}} @align='end' />
      </LatticeGrid>
    </div>
  </div>
</template>
