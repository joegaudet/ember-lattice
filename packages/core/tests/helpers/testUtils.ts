// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/tests/helpers/testUtils.ts @ 9.3.1.
import type { vi } from 'vitest'
import type { Person } from '../fixtures/data/types.ts'

export const createArrayOfNumbers = (length: number) => {
  return Array.from({ length }, (_, i) => i)
}

export const getPeopleIds = (people: Array<Person>, usePersonId: boolean = false) => {
  return people.map((person, index) => (usePersonId ? person.id : `${index}`))
}

export function getUpdaterResult(mock: ReturnType<typeof vi.fn>, input: unknown) {
  const updaterFn = mock.mock.calls[0]?.[0]
  return updaterFn?.(input)
}
