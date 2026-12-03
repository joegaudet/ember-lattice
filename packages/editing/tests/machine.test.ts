import { describe, expect, it } from 'vitest'
import { EditMachine, EditState } from '../src/machine.ts'

describe('EditMachine', () => {
  it('goes viewing, editing, validating, saving, saved', () => {
    const m = new EditMachine()
    expect(m.state).toBe(EditState.Viewing)
    m.begin()
    expect(m.state).toBe(EditState.Editing)
    m.validate()
    expect(m.state).toBe(EditState.Validating)
    m.save()
    expect(m.state).toBe(EditState.Saving)
    m.resolve()
    expect(m.state).toBe(EditState.Saved)
  })

  it('goes back to editing when the value is not valid, and to failed when the save fails', () => {
    const m = new EditMachine()
    m.begin()
    m.validate()
    m.invalid()
    expect(m.state).toBe(EditState.Editing)
    m.validate()
    m.save()
    m.reject()
    expect(m.state).toBe(EditState.Failed)
  })

  it('cancels from editing to viewing, and refuses a save from editing', () => {
    const m = new EditMachine()
    m.begin()
    m.cancel()
    expect(m.state).toBe(EditState.Viewing)
    m.begin()
    expect(m.can.save).toBe(false)
    expect(() => m.save()).toThrow()
  })
})
