"""The submit cost on a 10,000-cell doc (ADR 0020).

The target is 50 ms. The bound here is wider, so a slow CI runner does not fail it. The test
prints the median.
"""

import asyncio
import time

from lattice_grid.collab import DocServer, Json, MemoryStore
from lattice_grid.collab.ironcalc import IronCalcEngine


def big_doc() -> Json:
    """1,000 rows of 9 numbers and one range formula."""
    rows = [f"r{r}" for r in range(1, 1001)]
    cols = [f"c{c}" for c in range(1, 11)]
    cells: list[Json] = []
    for r in rows:
        cells += [{"row": r, "col": c, "value": 1} for c in cols[:-1]]
        cells.append({"row": r, "col": "c10", "formula": f"=SUM({{{{c1,{r}:c9,{r}}}}})"})
    return {"sheets": [{"id": "s1", "name": "Sheet1", "rows": rows, "cols": cols, "cells": cells}]}


def test_applies_one_submit_on_a_10000_cell_doc_in_less_than_250_ms() -> None:
    async def go() -> list[float]:
        server = DocServer(store=MemoryStore(), engine=IronCalcEngine)
        await server.create("d1", big_doc())
        inbox: list[Json] = []
        conn = server.connect(inbox.append)
        await conn.receive({"v": 1, "type": "join", "docId": "d1", "clientId": "a", "sinceSeq": 0})
        times: list[float] = []
        for i in range(1, 12):
            started = time.perf_counter()
            op = {"type": "setCell", "sheet": "s1", "row": f"r{i}", "col": "c1", "value": i + 1}
            await conn.receive(
                {
                    "v": 1,
                    "type": "submit",
                    "docId": "d1",
                    "clientId": "a",
                    "opId": f"a-{i}",
                    "baseSeq": i - 1,
                    "ops": [op],
                }
            )
            times.append(time.perf_counter() - started)
        last = inbox[-1]
        assert (last["type"], last["seq"]) == ("ops", 11)
        assert {"sheet": "s1", "row": "r11", "col": "c10", "value": 20} in last["changes"]
        return times

    times = asyncio.run(go())
    median = sorted(times[1:])[5] * 1000
    print(f"\n  collab submit, 10,000 cells (Python): {median:.1f} ms (median of 10)")
    assert median < 250
