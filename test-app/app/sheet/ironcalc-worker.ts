// The IronCalc engine in a module worker, for the /sheet demo and the sheet gate (ADR 0017).
import { createIronCalcEngine, serveEngine } from '@ember-lattice/formula-ironcalc'

serveEngine(self, () => createIronCalcEngine())
