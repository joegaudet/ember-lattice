# S5 Q2: can the host register a custom function?

Answer: no. IronCalc 0.9.1 has no API for a host function, in Rust or in JS.

Evidence (paths are in `vendor/IronCalc/base/src`, tag v0.9.1):

- `functions/mod.rs:29`: `pub enum Function` is a closed enum. `Function::into_iter()` at
  `functions/mod.rs:1620` returns `IntoIter<Function, 497>`: 497 built-in functions.
- `functions/mod.rs:568`: name lookup (`Functions::lookup`) compares the name with the fields of a
  fixed struct. An unknown name gives `#NAME?`.
- `functions/mod.rs:2313`: `evaluate_function` dispatches with a hard `match kind { ... }`.
- A search for `register`, `custom function`, `udf` and `callback` in `base/src` and `bindings/`
  finds no hook. The npm `wasm.d.ts` (0.9.1) has no such method.

What works without a fork:

- A `LAMBDA` in a defined name acts as a user function inside formulas:
  `newDefinedName("DOUBLE", null, "LAMBDA(x,x*2)")`, then `=DOUBLE(21)` gives 42.
  See `s5/workbook.test.mjs` and `s6/fixture.json`. This covers only functions that can be written
  as formulas. It cannot call JS, Ruby or Python code.

Consequence: the plan's "Lattice function layer from formula.js" is not possible. A missing
function must be added upstream in Rust (or in a fork).
