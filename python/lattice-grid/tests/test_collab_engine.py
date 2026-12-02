"""The IronCalc WASI engine: it keeps the workbook and applies each batch in place (ADR 0020)."""

from typing import Any

from lattice_grid.collab import Json
from lattice_grid.collab.ironcalc import IronCalcEngine


def sheet_doc(cells: list[Json]) -> Json:
    rows, cols = ["r1", "r2", "r3"], ["c1", "c2"]
    return {"sheets": [{"id": "s1", "name": "Sheet1", "rows": rows, "cols": cols, "cells": cells}]}


BASE: list[Json] = [
    {"row": "r1", "col": "c1", "value": 2},
    {"row": "r2", "col": "c1", "value": 3},
    {"row": "r3", "col": "c1", "formula": "=SUM({{c1,r1:c1,r2}})"},
]


def change(row: str, col: str, value: Any) -> Json:
    return {"sheet": "s1", "row": row, "col": col, "value": value}


def loaded() -> IronCalcEngine:
    engine = IronCalcEngine()
    engine.load(sheet_doc(BASE))
    return engine


def test_gives_only_the_values_that_change_after_an_apply() -> None:
    op = {"type": "setCell", "sheet": "s1", "row": "r1", "col": "c1", "value": 10}
    assert loaded().apply([op]) == [change("r1", "c1", 10), change("r3", "c1", 13)]


def test_gives_a_null_change_for_a_cell_that_an_op_cleared() -> None:
    op = {"type": "setCell", "sheet": "s1", "row": "r2", "col": "c1"}
    assert loaded().apply([op]) == [change("r2", "c1", None), change("r3", "c1", 2)]


def test_reads_the_text_of_an_error_code_as_text_not_as_an_error() -> None:
    cells = [
        {"row": "r1", "col": "c1", "formula": '="#N/A"'},
        {"row": "r2", "col": "c1", "formula": "=NA()"},
    ]
    values = IronCalcEngine().load(sheet_doc(cells))
    assert [v["value"] for v in values] == ["#N/A", {"error": "#N/A"}]


def test_moves_the_cells_and_the_ranges_on_an_insert() -> None:
    ops: list[Json] = [
        {"type": "insertRows", "sheet": "s1", "ids": ["rx"], "before": "r2"},
        {"type": "setCell", "sheet": "s1", "row": "rx", "col": "c1", "value": 10},
    ]
    assert loaded().apply(ops) == [change("rx", "c1", 10), change("r3", "c1", 15)]


def test_moves_a_range_end_that_a_delete_removes_inward_as_excel_does() -> None:
    op = {"type": "deleteRows", "sheet": "s1", "ids": ["r2"]}
    assert loaded().apply([op]) == [change("r3", "c1", 2)]


def test_gives_ref_for_a_range_that_a_delete_removes_in_full_as_a_fresh_load_does() -> None:
    op = {"type": "deleteRows", "sheet": "s1", "ids": ["r1", "r2"]}
    assert loaded().apply([op]) == [change("r3", "c1", {"error": "#REF!"})]


def test_uses_the_real_sheet_names_also_after_a_rename() -> None:
    ops: list[Json] = [
        {"type": "renameSheet", "id": "s1", "name": "Totals"},
        {
            "type": "setCell",
            "sheet": "s1",
            "row": "r2",
            "col": "c2",
            "formula": '=INDIRECT("Totals!A1")',
        },
    ]
    assert loaded().apply(ops) == [change("r2", "c2", 2)]
