import { module, test } from 'qunit'
import { click } from '@ember/test-helpers'
import { addCopyButtons } from 'docs-app/code-copy'

function prose(): HTMLElement {
  const element = document.createElement('article')
  element.innerHTML =
    '<p>Text</p><pre class="shiki"><code>pnpm add @ember-lattice/ember</code></pre>' +
    '<figure class="example"><pre><code>example code</code></pre></figure>' +
    // The API reference shows a name in a <pre> with no <code>: that is not a code block.
    '<pre class="typedoc__name">@table</pre>'
  return element
}

module('Unit | addCopyButtons', function () {
  test('gives each prose code block one copy button, and leaves examples alone', function (assert) {
    const element = prose()
    addCopyButtons(element)
    addCopyButtons(element)
    assert.strictEqual(element.querySelectorAll('button.code-copy').length, 1)
    assert.dom('pre.shiki button.code-copy', element).hasText('Copy')
    assert.dom('pre.shiki button.code-copy', element).hasAttribute('type', 'button')
    assert.dom('.example button', element).doesNotExist()
    assert.dom('pre.typedoc__name', element).hasText('@table')
  })

  test('a click copies the code, not the button text', async function (assert) {
    const element = prose()
    document.querySelector('#ember-testing')!.append(element)
    addCopyButtons(element)
    const copied: string[] = []
    // An own property hides the prototype's getter; the delete below shows it again.
    Object.defineProperty(navigator, 'clipboard', {
      configurable: true,
      value: { writeText: async (text: string) => void copied.push(text) },
    })
    try {
      await click(element.querySelector('button.code-copy')!)
      assert.deepEqual(copied, ['pnpm add @ember-lattice/ember'])
      assert.dom('button.code-copy', element).hasText('Copied')
    } finally {
      delete (navigator as { clipboard?: unknown }).clipboard
      element.remove()
    }
  })
})
