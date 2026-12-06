---
'@ember-lattice/test-support': patch
---

`@ember-lattice/test-support` accepts Harnessed 0.11. The range of `@harnessed-ts/core` and
`@harnessed-ts/dom` is `^0.10.0 || ^0.11.0`, so the harnesses can share the copy of Harnessed
of an app on 0.10 or on 0.11. The test app and the guide now run on 0.11, and the whole gate
passes with it. 0.11 adds only new exports to the API that the harnesses use.
