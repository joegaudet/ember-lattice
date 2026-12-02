// The edit machine (plan section 7, decision 20). Each cell edit gets its own machine, so a save
// that is still in flight does not block the next edit.
import { Machine, State, transition } from '@switchyard-ts/core'

export class EditState extends State {
  declare private readonly brand: never
  static Viewing = EditState.of('viewing')
  static Editing = EditState.of('editing')
  static Validating = EditState.of('validating')
  static Saving = EditState.of('saving')
  static Saved = EditState.of('saved')
  static Failed = EditState.of('failed')
}

export class EditMachine extends Machine<EditState> {
  static override strict = true

  @transition({ from: EditState.Viewing, to: EditState.Editing })
  begin() {}

  @transition({ from: EditState.Editing, to: EditState.Validating })
  validate() {}

  /** The value is not valid: the editor stays open with the errors. */
  @transition({ from: EditState.Validating, to: EditState.Editing })
  invalid() {}

  @transition({ from: EditState.Validating, to: EditState.Saving })
  save() {}

  @transition({ from: EditState.Saving, to: EditState.Saved })
  resolve() {}

  @transition({ from: EditState.Saving, to: EditState.Failed })
  reject() {}

  @transition({ from: [EditState.Editing, EditState.Validating], to: EditState.Viewing })
  cancel() {}
}
