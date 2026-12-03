// The bench page for bench/run.mjs (ADR 0008).
import DemoPage from 'test-app/components/demo-page'
import BenchPage from 'test-app/bench/bench-page'

<template>
  <DemoPage
    @title="Bench"
    @summary="The bench scenarios of bench/run.mjs: first-render-50k, scroll-1m and sort-100k."
  >
    <BenchPage />
  </DemoPage>
</template>
