// S6: the same .wasm gives identical results in Node, Python and Ruby, and the expected values.
// Run the three hosts first (see README), then: volta run --node 24.11.1 node --test s6/compare.test.mjs
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

const load = f => JSON.parse(readFileSync(new URL(`../results/${f}`, import.meta.url), 'utf8'))
const fx = JSON.parse(readFileSync(new URL('./fixture.json', import.meta.url), 'utf8'))
const hosts = ['s6-node.json', 's6-python.json', 's6-ruby.json'].map(load)

test('all three hosts give bit-identical results', () => {
  const [n, ...rest] = hosts
  for (const h of rest) {
    assert.deepEqual(h.before, n.before, h.host)
    assert.deepEqual(h.after, n.after, h.host)
    assert.equal(h.generatedSha256, n.generatedSha256, h.host)
  }
  console.log(
    hosts.map(h => `${h.host}: load ${h.loadMs} ms, first evaluate ${h.evalMs} ms`).join('\n'),
  )
})

test('results match the fixture', () => {
  const [n] = hosts
  fx.expect.forEach(
    ([, , , want], i) =>
      want !== null && assert.equal(n.before[i][3], want, JSON.stringify(n.before[i])),
  )
  fx.expectAfterEdit.forEach(([, , , want], i) =>
    assert.equal(n.after[i][3], want, JSON.stringify(n.after[i])),
  )
})
