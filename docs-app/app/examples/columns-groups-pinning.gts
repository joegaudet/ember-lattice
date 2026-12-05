import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money, statusText } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders()
const orderId = (order: Order) => String(order.id)

<template>
  <div class='demo-frame'>
    <LatticeGrid @data={{orders}} @getRowId={{orderId}} @label='Orders' as |g|>
      {{! A pinned column stays at the inline start or the inline end when the grid scrolls. }}
      <g.Column
        @id='id'
        @label='Order'
        @size={{80}}
        @align='end'
        @pinned='start'
        @resizable={{true}}
      />
      {{! A column group gives a group header row. }}
      <g.ColumnGroup @id='who' @label='Customer' as |c|>
        <c.Column @id='customer' @label='Name' @size={{180}} @resizable={{true}} />
        <c.Column @id='region' @label='Region' @size={{110}} @resizable={{true}} />
      </g.ColumnGroup>
      <g.ColumnGroup @id='state' @label='Delivery' as |c|>
        <c.Column
          @id='status'
          @label='Status'
          @size={{110}}
          @format={{statusText}}
          @resizable={{true}}
        />
        <c.Column @id='date' @label='Date' @size={{130}} @resizable={{true}} />
        <c.Column @id='items' @label='Items' @size={{90}} @minSize={{60}} @resizable={{true}} />
      </g.ColumnGroup>
      <g.Column
        @id='total'
        @label='Total'
        @size={{110}}
        @format={{money}}
        @align='end'
        @pinned='end'
        @resizable={{true}}
      />
    </LatticeGrid>
  </div>
</template>
