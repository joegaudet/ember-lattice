// The page surface of a story: an optional title and caption, an optional toolbar of Joinery
// controls, and the story below. The colors are Joinery tokens, so the surface follows the light
// and the dark theme, and axe can check the contrast on a solid background. With `@height`, the
// story goes in a frame of that block size, because a virtual surface needs a height.
import type { TOC } from '@ember/component/template-only'
import { htmlSafe } from '@ember/template'

const frame = (height: string) => htmlSafe(`block-size: ${height}; inline-size: 100%`)

const Surface: TOC<{
  Args: { title?: string; caption?: string; height?: string }
  Blocks: { default: []; toolbar: [] }
}> = <template>
  <section class="story-surface">
    {{#if @title}}
      <h2 class="story-surface-title">{{@title}}</h2>
    {{/if}}
    {{#if @caption}}
      <p class="story-surface-caption">{{@caption}}</p>
    {{/if}}
    {{#if (has-block "toolbar")}}
      <div class="story-surface-toolbar">{{yield to="toolbar"}}</div>
    {{/if}}
    {{#if @height}}
      <div style={{frame @height}}>{{yield}}</div>
    {{else}}
      {{yield}}
    {{/if}}
  </section>
</template>

export default Surface

/** A row of Joinery controls, for a toolbar inside the story. */
export const Toolbar: TOC<{ Blocks: { default: [] } }> = <template>
  <div class="story-surface-toolbar">{{yield}}</div>
</template>
