// The undo and redo stack (plan section 7). An op holds the values before and after, so its
// inverse is the same op applied the other way.

export class UndoStack<Op> {
  private done: Op[] = []
  private undone: Op[] = []

  get canUndo() {
    return this.done.length > 0
  }

  get canRedo() {
    return this.undone.length > 0
  }

  /** A new op. It clears the redo list. */
  push(op: Op) {
    this.done.push(op)
    this.undone = []
  }

  /** Removes an op that did not apply (a failed save). */
  remove(op: Op) {
    this.done = this.done.filter(o => o !== op)
    this.undone = this.undone.filter(o => o !== op)
  }

  /** The op to undo: apply its inverse. */
  undo(): Op | undefined {
    const op = this.done.pop()
    if (op !== undefined) this.undone.push(op)
    return op
  }

  /** The op to do again. */
  redo(): Op | undefined {
    const op = this.undone.pop()
    if (op !== undefined) this.done.push(op)
    return op
  }
}
