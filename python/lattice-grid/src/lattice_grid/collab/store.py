"""Where the server keeps the op log and the snapshots: a port of store.ts."""

from __future__ import annotations

import copy
from typing import Protocol

from lattice_grid.collab.wire import Json

# A log entry: {seq, clientId, opId, ops, changes}.
LogEntry = Json
# A snapshot: {seq, doc, axes}. `axes` is the full row and column order (the tombstones).
Snapshot = Json


class CollabStore(Protocol):
    """A doc exists when it has a snapshot.

    Every method is async, so a database can implement it.
    """

    async def append(self, doc_id: str, entry: LogEntry) -> None: ...

    async def entries(
        self, doc_id: str, after_seq: int, up_to_seq: int | None = None
    ) -> list[LogEntry]:
        """The entries with ``after_seq < seq <= up_to_seq``, in order."""
        ...

    async def save_snapshot(self, doc_id: str, snapshot: Snapshot) -> None: ...

    async def snapshot(self, doc_id: str, at_or_before: int | None = None) -> Snapshot | None:
        """The last snapshot with ``seq <= at_or_before`` (default: the last one)."""
        ...


class MemoryStore:
    """A store in memory, for tests and for one process."""

    def __init__(self) -> None:
        self._logs: dict[str, list[LogEntry]] = {}
        self._snapshots: dict[str, list[Snapshot]] = {}

    async def append(self, doc_id: str, entry: LogEntry) -> None:
        self._logs.setdefault(doc_id, []).append(copy.deepcopy(entry))

    async def entries(
        self, doc_id: str, after_seq: int, up_to_seq: int | None = None
    ) -> list[LogEntry]:
        top = float("inf") if up_to_seq is None else up_to_seq
        log = self._logs.get(doc_id, [])
        return copy.deepcopy([e for e in log if after_seq < e["seq"] <= top])

    async def save_snapshot(self, doc_id: str, snapshot: Snapshot) -> None:
        found = self._snapshots.setdefault(doc_id, [])
        found.append(copy.deepcopy(snapshot))
        found.sort(key=lambda s: int(s["seq"]))

    async def snapshot(self, doc_id: str, at_or_before: int | None = None) -> Snapshot | None:
        top = float("inf") if at_or_before is None else at_or_before
        found = [s for s in self._snapshots.get(doc_id, []) if s["seq"] <= top]
        return copy.deepcopy(found[-1]) if found else None
