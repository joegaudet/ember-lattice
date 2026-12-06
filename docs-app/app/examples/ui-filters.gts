import { LatticeGrid } from '@ember-lattice/ember'
import { GridColumnMenu, GridFloatingFilter, QuickFilter, StatusBar } from '@ember-lattice/ui'
import { makeOrders, money } from './data/orders.ts'
import type { Order } from './data/orders.ts'
import { uiFeatures, uiOptions } from './data/ui-features.ts'

const orders = makeOrders()
const orderId = (order: Order) => String(order.id)

<template>
  <div class='demo-frame demo-frame-tall'>
    <LatticeGrid
      @data={{orders}}
      @getRowId={{orderId}}
      @features={{uiFeatures}}
      @tableOptions={{uiOptions}}
      @label='Orders'
      @floatingFilter={{GridFloatingFilter}}
    >
      <:columns as |g|>
        <g.Column @id='id' @label='Order' @size={{90}} @sortable={{true}} />
        {{! @filter is the filter UI. The column menu goes in the header, after the label. }}
        <g.Column
          @id='customer'
          @label='Customer'
          @size={{190}}
          @sortable={{true}}
          @filterFn='node'
          @filter='text'
          @headerEnd={{GridColumnMenu}}
        />
        <g.Column
          @id='region'
          @label='Region'
          @size={{130}}
          @sortable={{true}}
          @filterFn='node'
          @filter='set'
          @headerEnd={{GridColumnMenu}}
        />
        <g.Column
          @id='total'
          @label='Total'
          @size={{130}}
          @sortable={{true}}
          @filterFn='node'
          @filter='number'
          @headerEnd={{GridColumnMenu}}
          @format={{money}}
          @align='end'
        />
        <g.Column
          @id='date'
          @label='Date'
          @size={{140}}
          @sortable={{true}}
          @filterFn='node'
          @filter='date'
        />
      </:columns>
      <:toolbar as |grid|>
        {{! The toolbar and the status bar blocks get the table of the grid. }}
        <div class='demo-bar'><QuickFilter @table={{grid.table}} @label='Search the orders' /></div>
      </:toolbar>
      <:statusBar as |grid|><StatusBar @table={{grid.table}} /></:statusBar>
    </LatticeGrid>
  </div>
</template>
