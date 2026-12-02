import { getRootElement } from '@ember/test-helpers'
import {
  setupApplicationTest as upstreamSetupApplicationTest,
  setupRenderingTest as upstreamSetupRenderingTest,
  setupTest as upstreamSetupTest,
  type SetupTestOptions,
} from 'ember-qunit'

// This file exists to provide wrappers around ember-qunit's
// test setup functions. This way, you can easily extend the setup that is
// needed per test type.

/**
 * The tests audit the light colours, as CI does: a local browser can follow the dark appearance
 * of the system. `.light` on `<html>` sets the colour scheme of the guide (app.css), and the
 * previews follow it (preview.ts, `pageIsDark`).
 */
function lightScheme(hooks: NestedHooks) {
  hooks.beforeEach(() => document.documentElement.classList.add('light'))
  hooks.afterEach(() => document.documentElement.classList.remove('light'))
}

function setupApplicationTest(hooks: NestedHooks, options?: SetupTestOptions) {
  upstreamSetupApplicationTest(hooks, options)
  lightScheme(hooks)

  // Additional setup for application tests can be done here.
  //
  // For example, if you need an authenticated session for each
  // application test, you could do:
  //
  // hooks.beforeEach(async function () {
  //   await authenticateSession(); // ember-simple-auth
  // });
  //
  // This is also a good place to call test setup functions coming
  // from other addons:
  //
  // setupIntl(hooks, 'en-us'); // ember-intl
  // setupMirage(hooks); // ember-cli-mirage
}

function setupRenderingTest(hooks: NestedHooks, options?: SetupTestOptions) {
  upstreamSetupRenderingTest(hooks, options)
  lightScheme(hooks)

  // The guide scopes each style to the previews that pick it (joinery-css.mjs), so a test
  // renders its example in Nova, the style a preview starts in, as an app's joinery.css does.
  // The root is also a stage, as a preview is: the theme's text colour and background, not the
  // guide's, which follow the colour scheme of the system.
  hooks.beforeEach(function () {
    const root = getRootElement() as Element
    root.setAttribute('data-style', 'nova')
    root.classList.add('guide-stage')
  })
  hooks.afterEach(function () {
    const root = getRootElement() as Element
    root.removeAttribute('data-style')
    root.classList.remove('guide-stage')
  })
}

function setupTest(hooks: NestedHooks, options?: SetupTestOptions) {
  upstreamSetupTest(hooks, options)

  // Additional setup for unit tests can be done here.
}

export { setupApplicationTest, setupRenderingTest, setupTest }
