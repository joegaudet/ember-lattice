import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money, statusText } from './data/orders.ts'
import type { Order } from './data/orders.ts'

// 1,000 orders: the grid renders only the rows in view.
const orders = makeOrders(1000)
const orderId = (order: Order) => String(order.id)

// The selection column and the order stay at the inline start when the grid scrolls.
// `__lattice_select` is the ID of the selection column.
const initialState = { columnPinning: { start: ['__lattice_select', 'id'], end: [] } }

<template>
  <div class='demo-frame'>
    <LatticeGrid
      @data={{orders}}
      @getRowId={{orderId}}
      @initialState={{initialState}}
      @label='Orders'
      as |g|
    >
      <g.SelectionColumn />
      <g.Column @id='id' @label='Order' @size={{80}} @sortable={{true}} @resizable={{true}} />
      <g.Column
        @id='customer'
        @label='Customer'
        @size={{180}}
        @sortable={{true}}
        @resizable={{true}}
      />
      <g.Column @id='region' @label='Region' @size={{100}} @sortable={{true}} @resizable={{true}} />
      <g.Column
        @id='status'
        @label='Status'
        @size={{100}}
        @sortable={{true}}
        @resizable={{true}}
        @format={{statusText}}
      />
      <g.Column
        @id='total'
        @label='Total'
        @size={{100}}
        @sortable={{true}}
        @resizable={{true}}
        @format={{money}}
        @align='end'
      />
      <g.Column @id='date' @label='Date' @size={{120}} @sortable={{true}} @resizable={{true}} />
    </LatticeGrid>
  </div>
</template>
