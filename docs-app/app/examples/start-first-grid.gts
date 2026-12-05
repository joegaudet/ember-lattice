import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders } from './data/orders.ts'

const orders = makeOrders()

<template>
  <div class='demo-frame'>
    <LatticeGrid @data={{orders}} @label='Orders' as |g|>
      <g.Column @id='id' @label='Order' />
      <g.Column @id='customer' @label='Customer' />
      <g.Column @id='total' @label='Total' />
    </LatticeGrid>
  </div>
</template>
