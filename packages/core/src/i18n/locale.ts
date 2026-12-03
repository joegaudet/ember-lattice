// The locale of Lattice: the text map, its English defaults, and an owner-scoped provider (ADR
// 0024). The provider keys on any object, so core imports nothing from `@ember/owner`: a
// component gives `getOwner(this)`. Each owner gets one atom, so a change of the text or the
// locale renders again each surface that read it.
import { Atom } from '../reactivity/atom.ts'
import { DEFAULT_LOCALE_TEXT } from './locale-text.ts'

export { DEFAULT_LOCALE_TEXT }

/** A key of the locale text map, such as `'ui.statusBar.total'`. */
export type LatticeLocaleKey = keyof typeof DEFAULT_LOCALE_TEXT

/** The full locale text map: one string for each key. Write a param as `{name}`. */
export type LatticeLocaleText = { readonly [K in LatticeLocaleKey]: string }

/**
 * Locale text that replaces some defaults. A plural key can also take the other plural
 * categories of a locale (`zero`, `two`, `few`, `many`), such as `'editing.pastedCells.few'`.
 */
export type LatticeLocaleTextOverride = Partial<LatticeLocaleText> & {
  readonly [key: `${string}.${'zero' | 'two' | 'few' | 'many'}`]: string
}

/** The names of the `{params}` in a template string type. */
type ParamNames<S> = S extends `${string}{${infer P}}${infer Rest}` ? P | ParamNames<Rest> : never

/** The params of a key: one string or number for each `{name}` in its English default. */
export type LatticeLocaleParams<K extends LatticeLocaleKey> = {
  readonly [P in ParamNames<(typeof DEFAULT_LOCALE_TEXT)[K]>]: string | number
}

/** A plural key: the part before `.one` and `.other`, such as `'editing.pastedCells'`. */
export type LatticePluralKey = LatticeLocaleKey extends infer K
  ? K extends `${infer Base}.other`
    ? Base
    : never
  : never

/** The settings of an owner: its text and the locale of numbers, dates and plurals. */
export interface LatticeLocaleSettings {
  text?: LatticeLocaleTextOverride
  /** A BCP 47 tag, such as `'de-DE'`. Default: the runtime locale. */
  locale?: string
}

/** The resolved locale of one surface. */
export interface LatticeLocale {
  readonly locale: string | undefined
  /** The text of a key, with its params filled in. */
  t<K extends LatticeLocaleKey>(key: K, params?: LatticeLocaleParams<K>): string
  /** The text of a plural key for `count`. The `count` param is filled in. */
  plural(key: LatticePluralKey, count: number, params?: Record<string, string | number>): string
}

/**
 * Fills each `{name}` in a template with its param. A number param shows in the locale. A
 * placeholder with no param stays as it is.
 */
export function formatText(
  template: string,
  params: Readonly<Record<string, string | number>> = {},
  locale?: string,
): string {
  return template.replace(/\{(\w+)\}/g, (match, name: string) => {
    const value = params[name]
    if (typeof value === 'number') return new Intl.NumberFormat(locale).format(value)
    // Core has no `@sindresorhus/is` dependency, as the atom code.
    return typeof value === 'string' ? value : match
  })
}

const owners = new WeakMap<object, Atom<LatticeLocaleSettings>>()

const atomOf = (owner: object) => {
  let atom = owners.get(owner)
  if (!atom) {
    atom = new Atom<LatticeLocaleSettings>({})
    owners.set(owner, atom)
  }
  return atom
}

/**
 * Sets the locale text and the locale for all Lattice surfaces of an owner (an app, or the
 * owner of a test). Call it again to change them: the surfaces render again.
 */
export function setLatticeLocale(owner: object, settings: LatticeLocaleSettings): void {
  atomOf(owner).set(settings)
}

/**
 * The locale of a surface: the English defaults, then the owner settings, then `override` (the
 * `@localeText` arg of a component). `locale` replaces the owner locale.
 */
export function latticeLocale(
  owner: object | undefined,
  override?: LatticeLocaleTextOverride,
  locale?: string,
): LatticeLocale {
  // Reading the atom consumes its tag, so a template that reads the text renders again.
  const settings = owner ? atomOf(owner).get() : {}
  const resolved = locale ?? settings.locale
  const lookup = (key: string): string | undefined =>
    (override as Record<string, string> | undefined)?.[key] ??
    (settings.text as Record<string, string> | undefined)?.[key] ??
    (DEFAULT_LOCALE_TEXT as Record<string, string>)[key]
  return {
    locale: resolved,
    t: (key, params) => formatText(lookup(key) ?? key, params, resolved),
    plural: (key, count, params) => {
      const category = new Intl.PluralRules(resolved).select(count)
      const template = lookup(`${key}.${category}`) ?? lookup(`${key}.other`) ?? key
      return formatText(template, { ...params, count }, resolved)
    },
  }
}
