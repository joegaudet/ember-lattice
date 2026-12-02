import { describe, expect, it } from 'vitest'
import { isDevelopingApp } from '@embroider/macros'

// The engine guards its debug code with `isDevelopingApp()`. The app build folds it away.
// Under Vitest, the macros Babel plugin makes it true, like a development build.
describe('@embroider/macros under Vitest', () => {
  it('isDevelopingApp() is true', () => {
    expect(isDevelopingApp()).toBe(true)
  })
})
