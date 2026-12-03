// The accessible names that the UI harnesses look for. They are the English defaults of the
// Lattice locale text (`DEFAULT_LOCALE_TEXT` of `@ember-lattice/core`), with the same keys. An app
// with other locale text gives the same map to `setUiNames`, so the harnesses find its parts.

const DEFAULT_NAMES = {
  'ui.statusBar.label': 'Grid status',
  'ui.toolbar.density': 'Density',
  'ui.quickFilter.label': 'Search all columns',
  'ui.sideBar.label': 'Tool panels',
  'ui.columnsPanel.label': 'Column tools',
  'ui.columnsPanel.tree': 'Columns',
  'ui.columnsPanel.pivotMode': 'Pivot mode',
  'ui.columnsPanel.rowGroups': 'Row groups',
  'ui.columnsPanel.values': 'Values',
  'ui.columnsPanel.columnLabels': 'Column labels',
  'ui.columnsPanel.aggregateOf': 'Aggregate of {column}',
  'ui.columnsPanel.showAs': 'Show {column} as',
  'ui.columnsPanel.remove': 'Remove {column}',
  'ui.columnMenu.trigger': '{column} column menu',
  'ui.contextMenu.label': 'Cell actions',
  'ui.headerEdit.input': 'Column name',
  'ui.headerEdit.rename': 'Rename {column}',
  'ui.find.label': 'Find in grid',
  'ui.filter.label': 'Filter {column}',
  'ui.filter.conditionPart': 'Filter {column} by condition',
  'ui.filter.valuesPart': 'Filter {column} by values',
  'ui.filter.condition': 'Condition',
  'ui.filter.value': 'Filter value',
  'ui.filter.valueTo': 'Filter value to',
  'ui.filter.searchValues': 'Search values',
  'ui.filter.selectAll': 'Select all',
  'ui.filter.values': 'Values',
  'ui.filter.groupFilter': 'Group filter',
  'ui.filter.groupFilterColumn': 'Filter column',
  'ui.advancedFilter.label': 'Advanced filter',
  'ui.advancedFilter.condition': 'Condition',
  'ui.advancedFilter.column': 'Column',
  'ui.advancedFilter.value': 'Value',
  'ui.advancedFilter.valueTo': 'Value to',
  'ui.advancedFilter.removeCondition': 'Remove condition',
  'ui.advancedFilter.group': 'Group {path}',
  'ui.advancedFilter.conditionAt': 'Condition {path}',
  'ui.advancedFilter.join': 'Join',
  'ui.advancedFilter.apply': 'Apply',
  'ui.advancedFilter.clear': 'Clear',
} as const

/** A key of a name that a UI harness looks for. */
export type UiNameKey = keyof typeof DEFAULT_NAMES

let names: Record<string, string> = { ...DEFAULT_NAMES }

/**
 * Gives the harnesses the locale text of the app: the same map as `setLatticeLocale` takes. Keys
 * that are not in it keep the English default. Call `resetUiNames` after the test.
 */
export function setUiNames(text: Readonly<Record<string, string>>): void {
  names = { ...DEFAULT_NAMES, ...text }
}

/** Puts back the English defaults. */
export function resetUiNames(): void {
  names = { ...DEFAULT_NAMES }
}

/** The name of a key, with its `{param}` values. */
export function uiName(key: UiNameKey, params: Readonly<Record<string, string>> = {}): string {
  return names[key]!.replace(/\{(\w+)\}/g, (all, param: string) => params[param] ?? all)
}

/** A pattern that matches the names of a key, with any value for each param. */
export function uiNamePattern(key: UiNameKey): RegExp {
  const parts = names[key]!.split(/\{\w+\}/)
  const escape = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
  return new RegExp(`^${parts.map(escape).join('(.+)')}$`)
}
