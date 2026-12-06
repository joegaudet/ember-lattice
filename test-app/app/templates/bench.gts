// The bench page for bench/run.mjs (ADR 0008). `/bench` runs the engine form, and
// `/bench?form=template` runs the template form.
import DemoPage from 'test-app/components/demo-page'
import BenchPage, { benchForm } from 'test-app/bench/bench-page'

/** The form of the page, from the URL that the bench harness loads. */
const formOfPage = () => benchForm(window.location.search)

<template>
  <DemoPage
    @title="Bench"
    @summary="The bench scenarios of bench/run.mjs: first-render-50k, scroll-1m and sort-100k. Add ?form=template for the template form."
  >
    <BenchPage @form={{(formOfPage)}} />
  </DemoPage>
</template>
