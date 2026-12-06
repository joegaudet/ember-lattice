// A grid in the template form makes its row model from `@rowModel` when it is a function
// (`ViewportRowModel.forGrid(...)`, ADR 0028). The grid then owns the model: it disconnects it
// when the grid goes, or when a new function makes a new model. A model that the app gives is the
// app's, and the grid does not disconnect it.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { tracked } from '@glimmer/tracking'
import { render, settled } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRowModel } from '@ember-lattice/ember'
import { constructTable } from '@ember-lattice/core'
import { features } from 'test-app/grid/fixtures'

/** A row model with no loaded rows. It counts the calls of `disconnect`. */
class CountingModel implements GridRowModel {
  disconnects = 0
  readonly rowCount = 3
  readonly displayCount = 3
  rowAt() {
    return undefined
  }
  setRange() {}
  disconnect() {
    this.disconnects += 1
  }
}

/** A `@rowModel` function that keeps each model that it makes. */
function maker() {
  const made: CountingModel[] = []
  const make = () => {
    const model = new CountingModel()
    made.push(model)
    return model
  }
  return { made, make }
}

module('Grid | the row model that the grid makes', function (hooks) {
  setupRenderingTest(hooks)

  test('the grid disconnects the model that it made when the grid goes', async function (assert) {
    class State {
      @tracked shown = true
    }
    const state = new State()
    const { made, make } = maker()
    await render(
      <template>
        {{#if state.shown}}
          <div style="block-size: 200px">
            <LatticeGrid @rowModel={{make}} @label="Orders" @rowHeight={{32}} as |g|>
              <g.Column @id="customer" @label="Customer" />
            </LatticeGrid>
          </div>
        {{/if}}
      </template>,
    )
    assert.strictEqual(made.length, 1, 'one model')
    assert.strictEqual(made[0]!.disconnects, 0, 'connected while the grid shows')
    await a11yAuditChecked()
    state.shown = false
    await settled()
    assert.strictEqual(made[0]!.disconnects, 1, 'disconnected one time')
  })

  test('a new @rowModel function: the grid disconnects the old model only', async function (assert) {
    class State {
      @tracked make: () => CountingModel
      constructor(make: () => CountingModel) {
        this.make = make
      }
    }
    const first = maker()
    const second = maker()
    const state = new State(first.make)
    await render(
      <template>
        <div style="block-size: 200px">
          <LatticeGrid @rowModel={{state.make}} @label="Orders" @rowHeight={{32}} as |g|>
            <g.Column @id="customer" @label="Customer" />
          </LatticeGrid>
        </div>
      </template>,
    )
    state.make = second.make
    await settled()
    assert.strictEqual(first.made.length, 1)
    assert.strictEqual(second.made.length, 1)
    assert.strictEqual(first.made[0]!.disconnects, 1, 'the old model is disconnected')
    assert.strictEqual(second.made[0]!.disconnects, 0, 'the new model is connected')
    await a11yAuditChecked()
  })

  test('the grid does not disconnect a model that the app gives', async function (assert) {
    class State {
      @tracked shown = true
    }
    const state = new State()
    const model = new CountingModel()
    const table = constructTable({
      features,
      data: [],
      columns: [{ id: 'customer', accessorKey: 'customer', header: 'Customer' }],
    })
    await render(
      <template>
        {{#if state.shown}}
          <div style="block-size: 200px">
            <LatticeGrid @rowModel={{model}} @table={{table}} @label="Orders" @rowHeight={{32}} />
          </div>
        {{/if}}
      </template>,
    )
    await a11yAuditChecked()
    state.shown = false
    await settled()
    assert.strictEqual(model.disconnects, 0)
  })
})
