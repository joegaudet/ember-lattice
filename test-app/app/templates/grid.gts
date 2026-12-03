// The Grid demo: 100k rows and 51 columns.
import DemoPage from 'test-app/components/demo-page'
import DemoGrid from 'test-app/grid/demo-grid'

<template>
  <DemoPage
    @title="Grid"
    @summary="100,000 rows and 50 columns, with row selection, pinned columns, a column group and component cells."
  >
    <DemoGrid />
  </DemoPage>
</template>
