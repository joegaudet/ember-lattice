import { module, test } from 'qunit'
import { PROTOCOL_VERSION } from '@ember-lattice/protocol'

module('Unit | smoke', function () {
  test('the workspace packages resolve', function (assert) {
    assert.strictEqual(PROTOCOL_VERSION, 1)
  })
})
