import { describe, expect, it } from 'vitest'
import { UndoStack } from '../src/undo.ts'

describe('UndoStack', () => {
  it('gives the inverse op on undo and the op on redo, and a new op clears redo', () => {
    const stack = new UndoStack<string>()
    expect(stack.undo()).toBeUndefined()
    stack.push('a')
    stack.push('b')
    expect(stack.undo()).toBe('b')
    expect(stack.canRedo).toBe(true)
    expect(stack.redo()).toBe('b')
    expect(stack.undo()).toBe('b')
    stack.push('c')
    expect(stack.canRedo).toBe(false)
    expect(stack.undo()).toBe('c')
    expect(stack.undo()).toBe('a')
    expect(stack.canUndo).toBe(false)
  })
})

describe('UndoStack.remove', () => {
  it('drops an op that did not apply', () => {
    const stack = new UndoStack<string>()
    stack.push('a')
    stack.push('b')
    stack.remove('b')
    expect(stack.undo()).toBe('a')
    expect(stack.canUndo).toBe(false)
  })
})
