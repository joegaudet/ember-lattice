# Browser checks

These checks open the theme fixture (`packages/theme/fixtures/grid.html`) in Chromium, Firefox
and WebKit. They record the layout facts that ADR 0003 and ADR 0004 need from real browsers:

- Pinned cells stay at the inline-start and inline-end edges after a horizontal scroll, in LTR
  and in RTL.
- The sign of `scrollLeft` in RTL. The check expects a negative value toward the inline end.
- The sticky header stays at the top after a vertical scroll to the end.
- The largest element height that the browser keeps (the height cap). A sizer of `SAFE_MAX`
  (10M px) must keep its height, and a `scrollTop` write near 10M px must read back within
  1 px.

The script is `scripts/browser-checks.mjs`, because the lint config covers `scripts/`. It builds
nothing. It serves the repository root over HTTP. Build the theme first.

```bash
pnpm --filter @ember-lattice/theme build
npx playwright install chromium firefox webkit
node --test scripts/browser-checks.mjs
BROWSERS=webkit node --test scripts/browser-checks.mjs
```

Each browser writes its results to `browser-checks/out/<browser>.json`. Git ignores this folder.
The CI job `browsers` runs one browser in each matrix job, on Linux. Playwright WebKit is not
Safari, so the WebKit values are an approximation of Safari.
