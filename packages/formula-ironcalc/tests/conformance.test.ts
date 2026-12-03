import { expect, it } from 'vitest'
import { CONFORMANCE_CASES, runConformance } from '@ember-lattice/formula'
import { newEngine } from './load.ts'

// IronCalc 0.9.1 bugs. When a fix lands upstream, this test fails: then remove the entry.
const KNOWN_FAILURES = [
  { name: 'logic and text', cell: 'B4', expected: 'a,b', actual: 'a,,b' }, // TEXTJOIN keeps ""
]

it(`passes the shared formula conformance suite (${CONFORMANCE_CASES.length} cases)`, async () => {
  expect(await runConformance(newEngine)).toEqual(KNOWN_FAILURES)
})
