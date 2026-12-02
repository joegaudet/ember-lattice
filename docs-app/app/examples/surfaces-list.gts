import { LatticeList } from '@ember-lattice/ember'
import { makeOrders, money, statusText } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders(200)
const idOf = (order: Order) => String(order.id)

// Cards: the list gets the number of lanes from its width (at least 200 px for each card).
<template>
  <div class='demo-frame'>
    <LatticeList
      @items={{orders}}
      @label='Orders'
      @getItemId={{idOf}}
      @layout='cards'
      @minCardWidth={{200}}
      @estimateSize={{72}}
      as |order|
    >
      <div class='demo-card'>
        {{! In a list, each item holds its own focusable content. }}
        <a href='#order-{{order.id}}'><strong>Order {{order.id}}</strong></a>
        <span>{{order.customer}}</span>
        <span>{{statusText order.status}} · {{money order.total}}</span>
      </div>
    </LatticeList>
  </div>
</template>
