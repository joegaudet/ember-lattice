import { tracked } from '@glimmer/tracking'

/**
 * The state of one cell. A cell component keeps its state here, not in its own `@tracked`
 * fields, because row slots recycle (ADR 0002). Each change replaces the record, so a template
 * that reads a value renders again.
 */
export class CellState {
  @tracked private _values: Readonly<Record<string, unknown>> = {}

  get(key: string): unknown {
    return this._values[key]
  }

  set(key: string, value: unknown): void {
    this._values = { ...this._values, [key]: value }
  }
}

/** `cell.state`: the cell states, keyed by row ID and column ID. */
export class CellStateStore {
  private _states = new Map<string, CellState>()

  /** The state of a cell. The first read makes it; this is not a tracked write. */
  for(rowId: string, columnId: string): CellState {
    const key = `${rowId}\u0000${columnId}`
    let state = this._states.get(key)
    if (!state) this._states.set(key, (state = new CellState()))
    return state
  }
}
