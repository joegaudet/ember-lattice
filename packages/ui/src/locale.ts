// The locale of a UI component (ADR 0024): the owner settings of `setLatticeLocale`, then the
// `@localeText` arg of the component.
import { getOwner } from '@ember/owner'
import { latticeLocale } from '@ember-lattice/core'
import type { LatticeLocale, LatticeLocaleTextOverride } from '@ember-lattice/core'

export interface LocaleArgs {
  /** Locale text that replaces the owner text and the English defaults for this component. */
  localeText?: LatticeLocaleTextOverride
  /** The locale of numbers, plurals and column type formats. Default: the owner locale. */
  locale?: string
}

export const localeOf = (
  component: object,
  override?: LatticeLocaleTextOverride,
  locale?: string,
): LatticeLocale => latticeLocale(getOwner(component), override, locale)
