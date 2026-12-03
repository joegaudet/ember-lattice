"""Helpers that load the shared conformance suite and compare responses (conformance/index.ts)."""

import json
import math
from datetime import date
from pathlib import Path
from typing import Any, TypeGuard

import sqlalchemy as sa

CASES = Path(__file__).resolve().parents[3] / "packages/protocol/conformance/cases.v1.json"


def suite() -> dict[str, Any]:
    data: dict[str, Any] = json.loads(CASES.read_text())
    return data


def _is_num(x: object) -> TypeGuard[int | float]:
    return isinstance(x, int | float) and not isinstance(x, bool)


def diff(a: object, e: object, path: str) -> list[str]:
    """`diff` from conformance/index.ts: numbers within 1e-9, same keys, same order."""
    if _is_num(a) and _is_num(e):
        ok = math.isclose(a, e, rel_tol=1e-9, abs_tol=1e-9)
        return [] if ok else [f"{path}: expected {e}, got {a}"]
    if isinstance(a, list) and isinstance(e, list):
        if len(a) != len(e):
            return [f"{path}: expected {len(e)} items, got {len(a)}"]
        return [
            d for i, (x, y) in enumerate(zip(a, e, strict=True)) for d in diff(x, y, f"{path}[{i}]")
        ]
    if isinstance(a, dict) and isinstance(e, dict):
        if sorted(a) != sorted(e):
            return [f"{path}: expected keys {sorted(e)}, got {sorted(a)}"]
        return [d for k in e for d in diff(a[k], e[k], f"{path}.{k}")]
    if a is e or (type(a) is type(e) and a == e):
        return []
    return [f"{path}: expected {json.dumps(e)}, got {json.dumps(a, default=str)}"]


def compare_response(actual: dict[str, Any], expected: dict[str, Any]) -> list[str]:
    out = diff(actual.get("rows"), expected["rows"], "rows")
    for k in ("count", "total", "pivotColumns"):
        out += diff(actual.get(k), expected.get(k), k)

    def presence(r: dict[str, Any]) -> str:
        c = r.get("cursor")
        return "none" if c is None else f"next:{'next' in c} prev:{'prev' in c}"

    if presence(actual) != presence(expected):
        out.append(f"cursor: expected {presence(expected)}, got {presence(actual)}")
    return out


_TYPES: dict[str, sa.types.TypeEngine[Any]] = {
    "string": sa.String(64),
    "boolean": sa.Boolean(),
    "date": sa.Date(),
}


def create_table(conn: sa.Connection, name: str, dataset: dict[str, Any]) -> sa.Table:
    """A table for a dataset. Numbers are integers when every value is an integer."""
    rows: list[dict[str, Any]] = dataset["rows"]
    meta = sa.MetaData()
    cols = []
    for c in dataset["columns"]:
        if c["type"] == "number":
            ints = all(isinstance(r.get(c["name"]), int | None) for r in rows)
            t: sa.types.TypeEngine[Any] = sa.Integer() if ints else sa.Float()
        else:
            t = _TYPES[c["type"]]
        cols.append(sa.Column(c["name"], t, primary_key=c.get("key") is True))
    table = sa.Table(name, meta, *cols)
    meta.drop_all(conn)
    meta.create_all(conn)
    dates = [c["name"] for c in dataset["columns"] if c["type"] == "date"]

    def load(r: dict[str, Any]) -> dict[str, Any]:
        return {**r, **{d: date.fromisoformat(r[d]) for d in dates if r.get(d) is not None}}

    conn.execute(table.insert(), [load(r) for r in rows])
    return table
