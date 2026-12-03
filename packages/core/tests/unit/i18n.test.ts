import { describe, expect, test } from 'vitest'
import { createCache, getValue } from '@glimmer/validator'
import {
  DEFAULT_LOCALE_TEXT,
  formatText,
  latticeLocale,
  setLatticeLocale,
} from '../../src/index.ts'

describe('formatText', () => {
  test('fills the named params', () => {
    expect(formatText('Sorted by {label}, {dir}', { label: 'Name', dir: 'up' })).toBe(
      'Sorted by Name, up',
    )
  })

  test('formats a number param in the locale', () => {
    expect(formatText('Total: {count}', { count: 12345 }, 'de-DE')).toBe('Total: 12.345')
  })

  test('keeps a placeholder that has no param', () => {
    expect(formatText('A {missing} B', {})).toBe('A {missing} B')
  })
})

describe('latticeLocale', () => {
  test('gives the English defaults for an owner with no settings', () => {
    const l = latticeLocale({})
    expect(l.t('ui.statusBar.total', { count: 3 })).toBe('Total: 3')
    expect(l.locale).toBeUndefined()
  })

  test('the owner text replaces a default, and the arg override replaces the owner text', () => {
    const owner = {}
    setLatticeLocale(owner, { text: { 'ui.statusBar.total': 'Gesamt: {count}' }, locale: 'de-DE' })
    expect(latticeLocale(owner).t('ui.statusBar.total', { count: 1000 })).toBe('Gesamt: 1.000')
    const local = latticeLocale(owner, { 'ui.statusBar.total': 'Alle: {count}' })
    expect(local.t('ui.statusBar.total', { count: 2 })).toBe('Alle: 2')
  })

  test('plural picks the plural category of the locale, and falls back to other', () => {
    const l = latticeLocale({})
    expect(l.plural('editing.pastedCells', 1)).toBe('Pasted 1 cell.')
    expect(l.plural('editing.pastedCells', 4)).toBe('Pasted 4 cells.')
    const owner = {}
    setLatticeLocale(owner, {
      locale: 'pl',
      text: { 'editing.pastedCells.few': '{count} komórki' },
    })
    expect(latticeLocale(owner).plural('editing.pastedCells', 3)).toBe('3 komórki')
    expect(latticeLocale(owner).plural('editing.pastedCells', 5)).toBe('Pasted 5 cells.')
  })

  test('a change of the owner settings invalidates a Glimmer cache that read the text', () => {
    const owner = {}
    const cache = createCache(() => latticeLocale(owner).t('ui.toolbar.label'))
    expect(getValue(cache)).toBe('Grid tools')
    setLatticeLocale(owner, { text: { 'ui.toolbar.label': 'Outils' } })
    expect(getValue(cache)).toBe('Outils')
  })

  test('each default is a non-empty string', () => {
    for (const value of Object.values(DEFAULT_LOCALE_TEXT)) expect(value).not.toBe('')
  })
})
