# S13: Joinery CSS cost under the grid

Status: research, 2026-12-02. Risk S13 in `docs/prd/2026-12-01-lattice-plan/index.html` section 11.

## Summary

- The cost is **style recalculation**, not layout. In the `scroll-1m` bench, the Chrome
  trace event `UpdateLayoutTree` takes 10.7 ms for each viewport jump with all the CSS. It
  takes 0.49 ms with only the Lattice CSS and the Joinery tokens. That is about 22×.
- The trace event `Layout` does not change. It is about 0.95 ms for each jump in every
  variant.
- The wall time of the scenario changes by about 1.5× (1471 ms against 975 ms).
- The "6× layout" in `packages/theme/README.md` and in the plan is most likely a forced
  reflow, which is style plus layout. With this method, style plus layout is about 8×
  (11.6 ms against 1.45 ms for each jump).
- Two Joinery sources cause about 90% of the extra cost:
  1. One hand-written `:has()` rule in `components/trace.css`. It doubles the count of
     elements that Chrome restyles on each jump (576 against 301).
  2. Tailwind's `*:` and `**:` variants (110 compiled rules). Each one compiles to a rule
     whose subject is `*`. Chrome must try these rules on every element.
- Formwright adds no measurable cost. The test app does not import
  `@ember-formwright/ember/theme.css`. The 11 `fw-*` rules in the page come from
  `joinery.css`.
- `contain` and `content-visibility` on the grid give no gain.

## Method

### Build and page

- Build: a **production** build of `test-app`, written to a scratch folder (not to
  `test-app/dist`):
  `NODE_ENV=production volta run --node 24.11.1 npx vite build --outDir <scratch>/dist`.
- The build gives one stylesheet, `assets/main-*.css` (400 KB). It holds the Joinery tokens
  and the `zinc` theme (unlayered `:root` and `.dark`), Tailwind's `@property` and
  `@keyframes` rules, `@layer joinery` (1,266 top-level rules) and `@layer lattice` (157
  top-level rules). With nested rules, there are 3,004 style rules. 184 of them contain
  `:has()`. The plan says "about 1,400 rules, 36 with `:has()`". That count is from an
  earlier pass and does not count nested rules.
- A small Node server served the build, with a fallback to `index.html` for `/bench`.

### Measurement

- Playwright (the library) with its headless Chromium 159.0.8154.6.
- For each sample: open a fresh page at `/bench` and wait for `window.__latticeBench`.
- Remove every `<link rel=stylesheet>` and `<style>`. Then add one `<style>` with the
  variant CSS. The variant is the built CSS, changed with PostCSS in memory. No file in a
  repo changed.
- Run `scroll-1m` once to warm up (first render and 50 jumps). Then record a Chrome trace
  (`devtools.timeline`) of a second `scroll-1m` run (50 jumps, the table is already
  rendered).
- From the trace, add the durations of all `UpdateLayoutTree` events (style) and all
  `Layout` events. Divide by 50. Each run had 50 `UpdateLayoutTree` events, so the division
  is correct.
- 5 rounds for each batch. In each round, the variants run one after the other, so drift on
  the machine hits all of them. The tables show the median and the min–max range.
- CPU throttle: **1×** (no throttle). The bench (ADR 0008) uses 4×. This research compares
  variants, so 1× is sufficient and faster.
- To rank single selectors, one extra trace used the `disabled-by-default-blink.debug`
  category (`SelectorStats` events). That instrumentation makes each recalc about 100×
  slower. Its numbers rank the rules only. No number in the tables comes from it.

### Machine load

- Apple M4, 10 cores, 24 GB, macOS 27.0.1.
- Other work ran on the machine at the same time. The 1-minute load average was 15 to 40
  during the 5-round batches, and up to 66 during the last two 1-round checks.
- The min–max range in a batch is mostly within 5% of the median. The `all` and `base`
  medians were the same in all five batches (10.68–11.12 ms and 0.48–0.52 ms). Thus the
  ratios are reliable. The absolute times are not: on an idle machine or a different CPU
  they will be different.

### Scripts

The scripts are in the session scratch folder, not in the repo:
`serve.mjs` (server), `measure.mjs` (one traced sample), `variants.cjs` and `exp.mjs` (the
CSS variants and the batch runner), `selstats.mjs` (selector stats). Raw results are in
`results.jsonl` in the same folder. The scratch folder can be deleted, so copy the scripts if
you need them again.

## Results

All numbers are **measured**. Style is `UpdateLayoutTree` ms for each jump. Layout is
about 0.95 ms for each jump in all rows, so the tables do not show it.

### Where the cost is (removal)

| Variant       | What it removes from `@layer joinery`                                           | Style ms/jump (min–max) |
| ------------- | ------------------------------------------------------------------------------- | ----------------------- |
| `all`         | nothing (the page as shipped)                                                   | 10.69 (10.52–11.00)     |
| `base`        | all of `@layer joinery` (Lattice CSS + Joinery tokens only)                     | 0.49 (0.47–0.51)        |
| `noHas`       | every rule with `:has()` (184)                                                  | 5.35 (5.28–5.51)        |
| `noUniv`      | the 110 `*:`/`**:` wrapper rules (`:is(& *)`, `:is(&>*)`) and the rules in them | 2.17 (2.02–2.24)        |
| `noHasNoUniv` | both of the above                                                               | 0.81 (0.75–0.94)        |
| `noTraceRule` | one rule: the `trace.css` overlay rule (see below)                              | 5.86 (5.74–6.17)        |
| `hasSlot`     | `:has()` rules with `data-slot` in the argument (79, includes the trace rule)   | 5.38 (5.30–5.49)        |
| `hasGroup`    | `group-has-*` rules, `:is(.group:has(…) &)` (28)                                | 10.70 (10.55–12.38)     |
| `hasSibling`  | `:has(~ …)` and `:has(+ …)` rules (12)                                          | 10.22 (10.17–10.31)     |
| `hasFocus`    | `:has(:focus…)` rules (27)                                                      | 10.61 (10.60–11.71)     |
| `noUnivHas`   | the 12 `:has()` rules inside a `*:` wrapper                                     | 10.57 (10.20–11.40)     |
| `noPreflight` | Joinery's scoped preflight, `:where([data-slot],[data-slot] *)`                 | 10.36 (10.00–10.98)     |
| `noDark`      | `dark:` rules, `&:is(.dark *)` (84)                                             | 10.76 (10.69–11.12)     |
| `onlyHas`     | all Joinery rules except the `:has()` rules                                     | 1.78 (1.71–2.09)        |
| `onlyUniv`    | all Joinery rules except the `*:`/`**:` wrappers                                | 5.32 (5.06–5.37)        |

The two causes are not additive. `onlyHas` (+1.3 ms) and `onlyUniv` (+4.8 ms) together are
less than `all` (+10.2 ms). The trace rule doubles the count of restyled elements, and the
wrapper rules make each restyled element more expensive. Thus each cause multiplies the
other.

### Restyled elements

`UpdateLayoutTree` reports `elementCount`. These are 1-round checks (measured):

| Variant                                | Elements restyled per jump | Style ms/jump | µs per element |
| -------------------------------------- | -------------------------- | ------------- | -------------- |
| `all`                                  | 576                        | 10.9          | 19             |
| `base`                                 | 297                        | 0.75          | 2.5            |
| `noHas`                                | 297                        | 6.3           | 21             |
| `noTraceRule`                          | 301                        | 6.1           | 20             |
| `flat` (wrappers flattened, see below) | 576                        | 4.4           | 7.7            |
| `fixBest` (both upstream fixes)        | 301                        | 2.5           | 8.4            |

The trace rule controls the scope (576 against about 300 elements). The wrapper rules
control the cost for each element.

### The top 3 costly rules

1. **The trace overlay rule** (one rule with 14 nested rules).
   - Source: `sy-joinery/packages/ember/src/components/trace.css`, lines 27–62, the block
     after the comment "Through an overlay's root (edited by hand)".
   - Component: Trace (`TraceLine` inside an overlay trigger).
   - Compiled selector:
     `:where(.jn-trace>:is([data-test-jn=dialog],…,[data-jn-tooltip-provider]),.jn-trace>[data-jn-tooltip-provider]>[data-test-jn=tooltip])>:has(>[data-slot=trace-line])`
   - The subject compound is `*:has(…)`. It is in Chrome's universal bucket.
   - Cost: removal takes style from 10.78 to 5.53–5.86 ms/jump (−46%), and the restyled
     elements from 576 to 301.
2. **Tailwind `**:` (descendant) wrappers**, `:is(& *)`, 36 rules.
   - Source: `src/styles/nova.css`, for example line 13 (accordion trigger,
     `**:data-[slot=accordion-trigger-icon]:…`), line 395 (command group,
     `**:[[cmdk-group-heading]]:…`), lines 314, 318, 551, 555, 559, 579, 820, 824, 832 and
     1037 (menu and select items, `focus:**:text-accent-foreground`). Also the tooltip,
     navigation menu and `jn-menu-translucent` rules.
   - In the selector-stats trace, `:is(& *)` had the highest match time of all selectors:
     165,888 match attempts and 0 matches in 8 recalcs.
3. **Tailwind `*:` (child) wrappers**, `:is(&>*)`, 74 rules.
   - Source: `src/styles/nova.css` (81 `*:`/`**:` uses in total, for example line 26
     alert, line 63 alert-dialog media, line 250 card, line 302 combobox content) and
     `src/components/` `trace.css` (7), `attachment.css` (5), `select.css` (3),
     `field.css` (3), `button-group.css` (3), `navigation-menu.css` (2), `avatar.css` (2),
     `code-block.css` (1).
   - Selector stats: second highest, 340,992 attempts and 0 matches.
   - Rules 2 and 3 together: removal takes style from 10.69 to 2.17 ms/jump (−80%) with
     the `:has()` rules present.

Not costly (measured): `dark:` rules (`&:is(.dark *)`, 84 rules), the `[dir=rtl] *`
rules, `group-has-*` rules, `:has(~ …)` rules, `:has(:focus…)` rules, and the scoped
preflight.

### Why (reasoned, not measured)

- Chrome sorts rules into buckets by the subject compound (class, id, tag, attribute). It
  tries a rule whose subject is `*` on every element. The grid restyles 300 to 576 elements
  on each jump.
- Tailwind v4 compiles `**:data-[slot=x]:ms-auto` to `:is(& *) { &[data-slot=x] { … } }`.
  The wrapper has no declarations, but Chrome keeps it as a rule with a universal subject.
  The selector stats show the wrappers, not the inner rules, as the costly entries.
- In the trace rule, the `:has()` is in the subject compound with `*`. Chrome then marks
  many elements as affected by `:has()`, and a DOM change restyles a larger part of the
  tree. The same `:has()` in Joinery's other trace rule, compiled to
  `:is(:where(.jn-trace)>*):has(>[data-slot=trace-line])`, is not costly (`noUnivHas`).
- These are explanations of the numbers. Nobody checked them in the Blink source.

## Proposals

### (a) Joinery, upstream

Each row is measured with a rewritten copy of the built CSS in the page.

| Fix                                                                         | Style ms/jump | Change |
| --------------------------------------------------------------------------- | ------------- | ------ |
| none (`all`)                                                                | 10.80         | —      |
| A1: rewrite the trace rule (`traceIs`)                                      | 6.24          | −42%   |
| A2: flatten the `*:`/`**:` wrappers (`flat`)                                | 4.32          | −60%   |
| A1 + A2 (`fixBest`)                                                         | 2.44          | −77%   |
| A1 + A2, and remove the 13 real universal rules (`fixBestAll`, upper bound) | 1.26          | −88%   |
| no Joinery components at all (`base`)                                       | 0.51          | −95%   |

**A1. Rewrite the trace overlay rule** (`components/trace.css`, lines 27–43). Put the
ancestor test in the subject compound, in front of `:has()`:

```css
/* before */
:where(.jn-trace > :is(…roots…), .jn-trace > :is([data-jn-tooltip-provider]) > :is([data-test-jn='tooltip']))
  > *:has(> [data-slot='trace-line']) { … }

/* after */
:is(:where(.jn-trace > :is(…roots…), .jn-trace > :is([data-jn-tooltip-provider]) > :is([data-test-jn='tooltip'])) > *)
  :has(> [data-slot='trace-line']) { … }
```

Write the second line directly after the `:is(…)`, with no space (it is one compound).

- The match is the same. The specificity is the same, (0,1,0): `:is()` takes the
  specificity of its argument, which is 0 because of `:where()`. This is **reasoned, not
  tested** with a computed-style comparison on a Joinery Trace page.
- Measured: 10.80 → 6.24 ms/jump, and 576 → 301 restyled elements.
- Not useful (measured): split the `:where()` list into two selectors (10.53), or remove
  the seven dead `&:not(*)` blocks of the other styles (10.43).

**A2. Flatten the `*:` and `**:` wrappers.** Do this as a post-process step in
`packages/ember/build-css.mjs`, after the Tailwind compile. Do not edit the 40+ `@apply`
strings by hand, because `scripts/extract-classes.mjs` makes them from upstream shadcn.

- The step: for each rule `:is(& *)` or `:is(&>*)` that holds only nested rules `&X`,
  write each nested rule as `& X` or `& > X` in the parent, and remove the wrapper. When
  `X` is `:is(<tag>)`, write the tag (`& > svg`).
- The Tailwind source equivalents, for a person who edits the sources:
  `**:data-[slot=x]:util` → `[&_[data-slot=x]]:util`, and `*:[svg]:util` →
  `[&>svg]:util`.
- The specificity does not change. For example, `:is(:where(.jn-a) *)[data-slot=x]` and
  `:where(.jn-a) [data-slot=x]` are both (0,1,0). This is **reasoned, not tested**.
- Measured: 10.69 → 4.32 ms/jump alone, and 10.80 → 2.44 with A1.

**A3. The 13 real universal rules.** These wrappers have their own declarations, so A2
cannot flatten them. Examples: `focus:**:text-accent-foreground` on menu and select items
(`nova.css` lines 314–1037), and `*:w-full` / `*:w-auto` in the field orientations.

- Removal (an upper bound, it changes the look): 2.44 → 1.26 ms/jump. **Measured.**
- A possible rewrite: give the item `color` and let the children inherit it, or limit the
  target, for example `[&_svg]:text-accent-foreground`. This changes behavior, so Joinery
  must decide. **Not measured.**

**A4. Ship the CSS for each component.** `@ember-joinery/ember` exports only
`./*.css` → `dist/*.css`, so an app must load all components. One CSS file for each
component would let an app load only what it uses. `base` (0.51 ms/jump) is the lower
bound. **Not measured** for a real subset.

### (b) An app, now

| Fix                                                                            | Style ms/jump | Change    |
| ------------------------------------------------------------------------------ | ------------- | --------- |
| none (`all`)                                                                   | 10.69         | —         |
| B1: put `@layer joinery` inside `@scope (:root) to (.lt-grid-root)` (`scoped`) | 3.34          | −69%      |
| B2: no Joinery component CSS (`base`)                                          | 0.49          | −95%      |
| add Formwright `theme.css` (`all+fw`)                                          | 10.75         | no change |

**B1. Scope Joinery out of the grid.** Wrap the Joinery CSS in
`@scope (:root) to (.lt-grid-root) { … }`. Then no Joinery rule matches inside the grid.

- CSS `@import` has no `scope()` condition yet, so the app needs a build step (PostCSS)
  that wraps `joinery.css`.
- Measured: 10.69 → 3.34 ms/jump. The restyled elements stay at 576, because the trace
  rule still affects the scope of the invalidation.
- Risk (**not tested**): a Joinery component inside a grid cell (a badge, a menu trigger)
  gets no Joinery styles. Elements at the scope root (`html`) also do not match selectors
  without `:scope`.

**B2. Load only the Joinery CSS that you use.** This is not possible with the shipped
files (see A4). An app can filter `joinery.css` with PostCSS and keep only the `jn-*`
classes of the components it renders. With no components, the cost is the `base` value.
The test app imports `joinery.css` but renders no `@ember-joinery/ember` component. It
uses only `@ember-joinery/primitives` and `@ember-joinery/chart`.

**Formwright.** The test app does not import `@ember-formwright/ember/theme.css`. When
this research added it, the cost did not change (10.75 against 10.78). The `fw-*` rules in
the page (11 rules) are Joinery's Formwright adapter in `joinery.css`. **Measured.**

### (c) Lattice

| Fix                                                                                     | Style ms/jump |
| --------------------------------------------------------------------------------------- | ------------- |
| none (`all`, same batch)                                                                | 11.12         |
| `.lt-grid-root { contain: strict }`                                                     | 10.58         |
| `.lt-row { contain: layout style }`                                                     | 10.67         |
| `.lt-body .lt-row { content-visibility: auto; contain-intrinsic-size: auto 32px }`      | 10.61         |
| no `data-slot` on rows (simulated: `data-slot` → `data-jn-slot` in Joinery's selectors) | 10.59         |

All **measured**. No change is larger than the noise (about 5%).

- `contain: style` scopes only counters and quotes. It does not scope selector matching or
  `:has()` invalidation. All rows are in the viewport, so `content-visibility: auto` skips
  almost nothing.
- Do not add `contain` or `content-visibility` for S13.

**C1. Rename the row attribute `data-slot`** (correctness, not speed).

- Each `.lt-row` has `data-slot` (the recycle slot index). Joinery and shadcn use
  `data-slot` as their component marker.
- Thus Joinery's scoped preflight in `src/css/base.css` (line 44,
  `:where([data-slot],[data-slot] *)`) applies to every row and every cell. It sets
  `box-sizing`, `border: 0 solid`, `margin: 0`, `padding: 0` and `outline-color`. The
  selector-stats trace had 9,072 matches in 8 recalcs.
- Rules with a `[data-slot]` subject also see the rows, for example
  `:where(.jn-button-group-orientation-*)>[data-slot]:not(:has(~[data-slot]))`.
- The rename did not change the speed (measured). It removes the unwanted cascade.
- A possible name: `data-lt-slot`. Places to change:
  `packages/ember/src/grid/lattice-grid.gts` (lines 325 and 412),
  `test-app/tests/grid/recycling-test.gts`,
  `test-app/tests/test-support/grid-harness-test.gts`, and `docs/prd/2026-12-01-m2-grid-contract/index.html`
  (line 63).

**C2. Bench.** The bench page loads all the test app CSS. Thus the `scroll-1m` numbers
include the Joinery cost today (wall 1471 ms against 975 ms without it, at 1× throttle).
Keep this in mind when you read bench results. A bench variant without Joinery CSS would
separate the two costs. **Not measured** in the harness.

## Recommendation for S13

1. Report A1 and A2 to Joinery, with this document and a trace. Together they remove about
   77% of the extra style cost (measured). This is the fix with the largest effect.
2. Document B1 as the app workaround until Joinery ships a fix. Include its risk for Joinery
   components in cells.
3. Rename the row `data-slot` attribute in Lattice (C1), for correctness.
4. Update `packages/theme/README.md` ("Performance") and the plan row: the cost is style
   recalc (about 22×), not layout. The wall time of `scroll-1m` is about 1.5× slower.

## What this research did not do

- No test on Firefox or Safari.
- No computed-style comparison to prove that A1 and A2 keep the Joinery look.
- No CPU throttle (the bench default is 4×).
- No check of the "why" section in the Blink source.
- One DOM shape only: the `scroll-1m` grid (about 700 elements, 28 rows in the DOM).
