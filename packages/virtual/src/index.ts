// The virtualizer, ported from TanStack Virtual (see PORT_MAP.md).
export * from './core/index.ts'
// Spike S3: scaled scroll above the browser element height cap (docs/adr/0003-scaled-scroll/index.html).
export * from './scaled-scroll.ts'
// The Ember bridge.
export { VirtualizerState } from './ember/virtualizer-state.ts'
export type { VirtualizerStateOptions } from './ember/virtualizer-state.ts'
export { default as VirtualScroll } from './ember/virtual-scroll.ts'
export type { ScrollElementTarget, VirtualScrollSignature } from './ember/virtual-scroll.ts'
export * from './edge-scroll.ts'
