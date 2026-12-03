#!/usr/bin/env node
//
// The Lattice CLI. `ember-lattice add <preset>` copies a Lattice preset into an Ember app.
// The presets come with Lattice 0.2 (milestone M2). Until then, the list is empty.

/** The presets that `add` can copy. Each preset is added at the milestone that builds it. */
export const PRESETS = []

const USAGE = `Usage: ember-lattice add <preset>

Copies a Lattice preset (a Grid, List, Board or Sheet setup) into your Ember app.
Known presets: ${PRESETS.length ? PRESETS.join(', ') : 'none yet (they come with Lattice 0.2)'}
`

const [command, name] = process.argv.slice(2)

if (command === '--help' || command === '-h') {
  process.stdout.write(USAGE)
  process.exit(0)
}

if (command === 'add' && name) {
  if (!PRESETS.includes(name)) {
    process.stderr.write(`Unknown preset "${name}".\n\n${USAGE}`)
    process.exit(1)
  }
}

process.stderr.write(USAGE)
process.exit(2)
