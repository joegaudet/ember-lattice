#!/usr/bin/env node
// `pnpm site:highlight`: highlights the code blocks of the landing page (docs/site/index.html)
// with Shiki, in the page itself, so that the page loads no highlighter from off the page.
// Each block names its language: `<pre data-lang="css"><code>…</code></pre>`. The script reads
// the text of each block again, so you can run it after you change a block.
//
//   pnpm site:highlight

import { readFileSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const repoRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const page = join(repoRoot, 'docs', 'site', 'index.html')

// The code blocks are dark in the two schemes, so one theme: the guide's dark theme, whose
// tokens meet WCAG AA contrast on a dark background.
const THEME = 'github-dark-high-contrast'

const decode = fragment =>
  fragment
    .replace(/<[^>]+>/g, '')
    .replace(/&#x3C;|&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&#x27;|&#39;/g, "'")
    .replace(/&quot;/g, '"')
    .replace(/&amp;/g, '&')

/** The page with each `<pre data-lang>` block highlighted. */
export async function highlightPage(html) {
  const require = createRequire(join(repoRoot, 'docs-app', 'package.json'))
  const { codeToHtml } = await import(pathToFileURL(require.resolve('shiki')).href)
  const blocks = /<pre data-lang="([\w-]+)"><code>([\s\S]*?)<\/code><\/pre>/g
  let out = html
  for (const [whole, lang, body] of html.matchAll(blocks)) {
    const shiki = await codeToHtml(decode(body), { lang, theme: THEME })
    const tokens = shiki.match(/<code>([\s\S]*)<\/code>/)[1]
    out = out.replace(whole, `<pre data-lang="${lang}"><code>${tokens}</code></pre>`)
  }
  return out
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  writeFileSync(page, await highlightPage(readFileSync(page, 'utf8')))
  console.log('docs/site/index.html')
}
