// The Sheet demo. `?gate` runs the sheet gate on 100k formula cells (ADR 0017).
import DemoPage from 'test-app/components/demo-page'
import DemoSheet from 'test-app/sheet/demo-sheet'

<template>
  <DemoPage
    @title="Sheet"
    @summary="A budget with formulas, formats, a note, a merge, a data bar and a list validation, on IronCalc in a worker."
  >
    <DemoSheet />
  </DemoPage>
</template>
