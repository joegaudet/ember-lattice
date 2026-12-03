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

/**
 * Runs `audit` with the Joinery dark tokens on (`.dark` on `<html>`), then puts the light tokens
 * back. A UI test audits in light, then in dark, with `a11yAuditChecked`.
 */
export async function inDarkTheme(audit: () => Promise<void>): Promise<void> {
  const root = document.documentElement
  const wasDark = root.classList.contains('dark')
  root.classList.add('dark')
  // Joinery parts have color transitions: axe must see the end colors.
  await Promise.all(document.getAnimations().map(a => a.finished.catch(() => undefined)))
  try {
    await audit()
  } finally {
    root.classList.toggle('dark', wasDark)
  }
}
