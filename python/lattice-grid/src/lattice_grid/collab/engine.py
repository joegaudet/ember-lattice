"""The formula engine seam of the doc server."""

from __future__ import annotations

from typing import Protocol

from lattice_grid.collab.wire import Json


class FormulaEngine(Protocol):
    """Computes the cell values of a doc.

    ``load`` takes a ``SheetDoc`` and gives the value of each cell with content.
    ``apply`` takes the ops of one submit and gives the computed values that changed
    (``CellChange`` dicts). It raises when it refuses an op; then the server calls ``load``
    again.
    """

    def load(self, doc: Json) -> list[Json]: ...

    def apply(self, ops: list[Json]) -> list[Json]: ...
