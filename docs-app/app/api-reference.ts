/**
 * The Reference section's index of a package: its entry points and what each exports, read
 * from the package's TypeDoc JSON (the file Kolay writes for `<APIDocs>`, refined by
 * api-docs.mjs, which gives each entry point a module named for its subpath). Each export says
 * where Kolay finds its declaration, so the page can render it with `<APIDocs>` or
 * `<ComponentSignature>`.
 */

/** TypeDoc's ReflectionKind values read here. */
const KIND = {
  Module: 2,
  Enum: 8,
  Variable: 32,
  Function: 64,
  Class: 128,
  Interface: 256,
  TypeAlias: 2097152,
  Reference: 4194304,
} as const

/** The part of a TypeDoc reflection's JSON read here. */
export interface Reflection {
  id: number
  name: string
  kind: number
  target?: number
  children?: Reflection[]
  type?: { type: string; name?: string; package?: string; target?: unknown; typeArguments?: Type[] }
  extendedTypes?: Type[]
  comment?: { summary?: { kind: string; text: string }[] }
}

interface Type {
  type: string
  name?: string
  package?: string
  target?: unknown
  typeArguments?: Type[]
}

export type ExportKind =
  | 'component'
  | 'modifier'
  | 'helper'
  | 'class'
  | 'function'
  | 'interface'
  | 'type'
  | 'enum'
  | 'constant'

/** One thing a module exports, and where Kolay finds its declaration. */
export interface ApiExport {
  /** The name it is imported by. */
  name: string
  kind: ExportKind
  /** The TypeDoc module that declares it, as `<APIDocs @module>` takes it. */
  module: string
  /** Its name in that module. */
  declaration: string
  /** For a component, the signature interface its docs render from, when it names one. */
  signature?: { module: string; name: string }
  /** The class it extends, for a class. */
  extends?: string
  /** The first sentence of its doc comment, as text. */
  summary?: string
}

/** An entry point of the package: what an app imports, and from where. */
export interface ApiModule {
  /** Its subpath: `index` for the package itself, `test-support`, `chart`. */
  id: string
  /** Where its exports are imported from: the package, or one of its subpaths. */
  importFrom: string
  exports: ApiExport[]
}

const ORDER: ExportKind[] = [
  'component',
  'modifier',
  'helper',
  'class',
  'function',
  'interface',
  'type',
  'enum',
  'constant',
]

const COMPONENT_TYPES = new Set(['TOC', 'TemplateOnlyComponent', 'ComponentLike'])
const MODIFIER_TYPES = new Set(['FunctionBasedModifier', 'PartModifier', 'ModifierLike'])

/** The text of a comment's first paragraph, with inline code kept as written. */
function summaryOf(reflection: Reflection): string | undefined {
  const parts = reflection.comment?.summary
  if (!parts?.length) return undefined
  const text = parts
    .map(part => part.text)
    .join('')
    .split(/\n\s*\n/)[0]!
    .replace(/\s+/g, ' ')
    .trim()
  return text || undefined
}

export function indexPackage(packageName: string, project: Reflection): ApiModule[] {
  const modules = (project.children ?? []).filter(child => child.kind === KIND.Module)

  const byId = new Map<number, { reflection: Reflection; module: Reflection }>()
  for (const module of modules) {
    for (const child of module.children ?? []) byId.set(child.id, { reflection: child, module })
  }

  const resolve = (reflection: Reflection, depth = 0): Reflection | undefined => {
    if (reflection.kind !== KIND.Reference) return reflection
    const target = reflection.target === undefined ? undefined : byId.get(reflection.target)
    return target && depth < 8 ? resolve(target.reflection, depth + 1) : undefined
  }

  const isComponentClass = (reflection: Reflection, depth = 0): boolean => {
    const base = reflection.extendedTypes?.[0]
    if (!base || depth > 8) return false
    if (base.package === '@glimmer/component') return true
    const target = typeof base.target === 'number' ? byId.get(base.target) : undefined
    return target ? isComponentClass(target.reflection, depth + 1) : false
  }

  const kindOf = (reflection: Reflection): ExportKind => {
    switch (reflection.kind) {
      case KIND.Class:
        if (isComponentClass(reflection)) return 'component'
        return reflection.extendedTypes?.[0]?.package === 'ember-modifier' ? 'modifier' : 'class'
      case KIND.Variable: {
        const name = reflection.type?.type === 'reference' ? reflection.type.name : undefined
        if (name && COMPONENT_TYPES.has(name)) return 'component'
        if (name && MODIFIER_TYPES.has(name)) return 'modifier'
        return 'constant'
      }
      case KIND.Function:
        return 'function'
      case KIND.Interface:
        return 'interface'
      case KIND.TypeAlias:
        return 'type'
      case KIND.Enum:
        return 'enum'
      default:
        return 'constant'
    }
  }

  /** A component's signature interface, when its type names one: `Component<RenderSignature>`. */
  const signatureOf = (reflection: Reflection): ApiExport['signature'] => {
    const argument =
      reflection.kind === KIND.Class
        ? reflection.extendedTypes?.[0]?.typeArguments?.[0]
        : reflection.type?.typeArguments?.[0]
    if (argument?.type !== 'reference' || typeof argument.target !== 'number') return undefined
    const target = byId.get(argument.target)
    if (!target || target.reflection.kind !== KIND.Interface) return undefined
    return { module: target.module.name, name: target.reflection.name }
  }

  return modules
    .map(module => {
      const exports = new Map<number, ApiExport>()
      for (const child of module.children ?? []) {
        const declaration = resolve(child)
        if (!declaration || exports.has(declaration.id)) continue
        const home = byId.get(declaration.id)?.module ?? module
        const kind = kindOf(declaration)
        const base = declaration.extendedTypes?.[0]?.name
        exports.set(declaration.id, {
          name: child.name === 'default' ? declaration.name : child.name,
          kind,
          module: home.name,
          declaration: declaration.name,
          ...(kind === 'component' && { signature: signatureOf(declaration) }),
          ...(kind === 'class' && base && { extends: base }),
          summary: summaryOf(declaration),
        })
      }
      return {
        id: module.name,
        importFrom: module.name === 'index' ? packageName : `${packageName}/${module.name}`,
        exports: [...exports.values()].sort(
          (a, b) => ORDER.indexOf(a.kind) - ORDER.indexOf(b.kind) || a.name.localeCompare(b.name),
        ),
      }
    })
    .filter(module => module.exports.length > 0)
    .sort((a, b) => (a.id === 'index' ? -1 : b.id === 'index' ? 1 : a.id.localeCompare(b.id)))
}
