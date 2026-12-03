// The key table of the guide page `features/locale.md` must agree with the locale text map.
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { expect, test } from 'vitest'
import { DEFAULT_LOCALE_TEXT } from '../../src/index.ts'

const page = join(import.meta.dirname, '../../../../docs-app/app/templates/features/locale.md')

test('the guide key table has each key of the map, with its English default, in order', () => {
  const rows = [...readFileSync(page, 'utf8').matchAll(/^\| `([^`]+)` +\| `([^`]*)` +\|$/gm)]
  expect(rows.map(([, key, value]) => [key, value])).toEqual(Object.entries(DEFAULT_LOCALE_TEXT))
})
