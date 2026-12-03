/** Words the sidebar spells in capitals. */
const ACRONYMS: Record<string, string> = {
  api: 'API',
  aria: 'ARIA',
  cli: 'CLI',
  csv: 'CSV',
  dom: 'DOM',
  rtl: 'RTL',
  ui: 'UI',
}

/** Small words that stay in lower case, except as the first word. */
const SMALL = new Set(['and', 'from', 'of', 'to'])

/** Names with a spelling of their own. */
const NAMES: Record<string, string> = {
  'ag-grid': 'AG Grid',
}

/**
 * A page or section's name in the sidebar, in title case: `row-models` → "Row Models",
 * `grid-ui` → "Grid UI", `state-and-views` → "State and Views". A section's `index` page is its
 * "Overview".
 */
export function title(name: string): string {
  const bare = name.replace(/\.(g[jt]s\.)?md$/, '')
  if (bare === 'index') return 'Overview'
  if (NAMES[bare]) return NAMES[bare]
  return bare
    .split('-')
    .filter(Boolean)
    .map((word, index) =>
      index > 0 && SMALL.has(word)
        ? word
        : (ACRONYMS[word] ?? word.charAt(0).toUpperCase() + word.slice(1)),
    )
    .join(' ')
}
