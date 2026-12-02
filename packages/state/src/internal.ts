import is from '@sindresorhus/is'

// JSON with sorted object keys, so the same state always gives the same string.
export function canonical(value: unknown): unknown {
  if (is.array(value)) return value.map(canonical)
  if (!is.plainObject(value)) return value
  return Object.fromEntries(
    Object.keys(value)
      .sort()
      .map(key => [key, canonical(value[key])]),
  )
}

export const sameJson = (a: unknown, b: unknown) =>
  JSON.stringify(canonical(a)) === JSON.stringify(canonical(b))

export const consoleWarn = (message: string) => console.warn(message)
