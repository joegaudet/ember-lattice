// The IronCalc engine of a sheet view, in a module worker, as in the test app (ADR 0017).
// It is outside `app/`, so the app build does not load it on the page.
import { createIronCalcEngine, serveEngine } from '@ember-lattice/formula-ironcalc'

serveEngine(self, () => createIronCalcEngine())
