# Kanban

A board of 30 tasks in three lanes. Drag a card to a different lane to change the status of
the task. With the keyboard, focus a card. Press Space. Move the card with the arrow keys.
Press Space again.

<Example @name="demos-kanban" @title="Drag to change the status" @fullWidth={{true}} />

## How it works

The board does not change the items. On a move, the app changes its data at once. Then it
sends the change to the server as a protocol `update` op. If the server does not save the
change, the card goes back.

```ts
move = async (task: Task, toLane: TaskStatus, toIndex: number) => {
  // … put the task in its new lane, at toIndex …
  const { results } = await this.source.mutate!([
    { type: 'update', id: idOf(task), changes: { status: toLane } },
  ])
  if (results[0]?.status !== 'ok') this.tasks = before
}
```

The server is the protocol code in a Web Worker (ADR 0025). The tasks load with one request.
