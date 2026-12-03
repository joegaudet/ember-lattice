import type { ComponentDefinition, StandardSchema } from '@ember-marquetry/core'
import type { MarquetryComponentSignature } from '@ember-marquetry/ember'

/** The signature of the registry component for the definition `D`. */
export type SignatureOf<D extends ComponentDefinition> = MarquetryComponentSignature<
  D['props'] extends StandardSchema<infer Output> ? Output : never
>
