// The test container shows a checkered gradient, and axe cannot check text contrast on it. An app
// page has a solid surface under the UI, so the UI tests give the container the Joinery page
// colors.
interface Hooks {
  beforeEach(fn: () => void): void
  afterEach(fn: () => void): void
}

export function setupPageSurface(hooks: Hooks) {
  const container = () => document.querySelector<HTMLElement>('#ember-testing')
  hooks.beforeEach(() => {
    container()?.style.setProperty('background', 'var(--background)')
    container()?.style.setProperty('color', 'var(--foreground)')
  })
  hooks.afterEach(() => {
    container()?.style.removeProperty('background')
    container()?.style.removeProperty('color')
  })
}
