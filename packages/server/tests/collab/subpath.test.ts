import { readFileSync, readdirSync } from 'node:fs'
import { describe, expect, it } from 'vitest'

const root = new URL('../../', import.meta.url)
const pkg = JSON.parse(readFileSync(new URL('package.json', root), 'utf8'))

describe('the ./collab subpath', () => {
  it('is in the package exports, so a browser bundle imports the doc server alone', () => {
    expect(pkg.exports['./collab']).toEqual({
      types: './dist/collab/index.d.ts',
      default: './dist/collab/index.js',
    })
  })

  it('imports nothing from kysely or from the SQL rows handler', () => {
    const dir = new URL('src/collab/', root)
    for (const file of readdirSync(dir)) {
      const source = readFileSync(new URL(file, dir), 'utf8')
      expect(source, file).not.toMatch(/from 'kysely'|from '\.\.\/rows'/)
    }
  })
})
