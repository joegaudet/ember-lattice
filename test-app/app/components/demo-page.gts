// The heading and the summary of one demo page, above its surface.
import type { TOC } from '@ember/component/template-only'

const DemoPage: TOC<{
  Args: { title: string; summary: string }
  Blocks: { default: []; actions: [] }
}> = <template>
  <section class="demo-page" aria-labelledby="demo-page-title">
    <div class="demo-page-head">
      <div>
        <h2 id="demo-page-title" class="demo-page-title">{{@title}}</h2>
        <p class="demo-page-summary">{{@summary}}</p>
      </div>
      {{#if (has-block "actions")}}
        <div class="demo-page-actions">{{yield to="actions"}}</div>
      {{/if}}
    </div>
    {{yield}}
  </section>
</template>

export default DemoPage
