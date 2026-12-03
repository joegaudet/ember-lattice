// A promise result as tracked state, for the async parts of a sheet cell.
import { tracked } from '@glimmer/tracking'

/** A promise result as tracked state: `value` is undefined until the promise ends. */
export class Later<T> {
  @tracked value: T | undefined
  constructor(promise: Promise<T>) {
    promise.then(
      v => (this.value = v),
      () => {},
    )
  }
}
