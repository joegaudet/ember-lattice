// Items for the `LatticeList` tests. The height of an item comes from its number, so the list
// has variable heights and keeps no layout data.
import { htmlSafe } from '@ember/template'
import type { TOC } from '@ember/component/template-only'

export interface Message {
  id: string
  n: number
  text: string
  height: number
}

/** A height from 30 px to 99 px. */
export const heightAt = (n: number) => 30 + ((Math.abs(n) * 37) % 70)

export const message = (n: number): Message => ({
  id: `m${n}`,
  n,
  text: `Message ${n}`,
  height: heightAt(n),
})

/** The messages `from` to `from + count - 1`. */
export const makeMessages = (count: number, from = 0): Message[] =>
  Array.from({ length: count }, (_, i) => message(from + i))

export const messageId = (m: Message) => m.id

const heightStyle = (m: Message) => htmlSafe(`block-size: ${m.height}px; box-sizing: border-box`)

/** An item with focusable content, for `role=list` (the items hold their own focus). */
export const MessageCard: TOC<{ Args: { message: Message } }> = <template>
  <div class="msg" style={{heightStyle @message}}>
    <button type="button">{{@message.text}}</button>
  </div>
</template>

/** Plain text, for `role=listbox` options and the feed. */
export const MessageText: TOC<{ Args: { message: Message } }> = <template>
  <div class="msg" style={{heightStyle @message}}>{{@message.text}}</div>
</template>

/** A feed article with a title: the list labels the article with `data-lt-item-title`. */
export const MessageArticle: TOC<{ Args: { message: Message } }> = <template>
  <div class="msg" style={{heightStyle @message}}>
    <h3 data-lt-item-title>{{@message.text}}</h3>
  </div>
</template>
