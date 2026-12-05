// NFR-3 of docs/prd/2026-12-04-template-configuration: a template-form grid with no `@features`
// costs at most 8 KB gzip more than an engine-form grid with the sizing feature only. The
// packages must be built (`pnpm build`), as in CI.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { LIMIT_BYTES, measure } from './bundle-size.mjs'

test('the template form costs at most 8 KB gzip more than the engine form', async () => {
  const { engine, template, difference } = await measure()
  assert.ok(engine > 0 && template > 0, 'both apps bundle')
  assert.ok(
    difference <= LIMIT_BYTES,
    `the template form is ${difference} bytes larger (limit ${LIMIT_BYTES})`,
  )
})
