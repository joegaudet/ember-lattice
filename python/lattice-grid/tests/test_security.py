"""Hostile requests: SQL in names, values and cursors, huge inputs and deep filters."""

from collections.abc import Iterator
from typing import Any

import pytest
import sqlalchemy as sa

from lattice_grid import LIMITS
from lattice_grid.sqlalchemy import RowsQuery
from tests.conformance import suite

COLUMNS: list[dict[str, Any]] = suite()["datasets"]["people"]["columns"]
EVIL = "ZQX'); DROP TABLE people; --"
BASE: dict[str, Any] = {
    "v": 1,
    "range": {"start": 0, "end": 100},
    "sort": [],
    "filter": None,
    "group": {"by": [], "keys": []},
    "aggregate": [],
}


def req(**kw: Any) -> dict[str, Any]:
    return {**BASE, **kw}


@pytest.fixture
def sql(engine: sa.Engine) -> Iterator[list[str]]:
    """Every SQL statement that the engine sends to the database."""
    seen: list[str] = []

    def listen(*args: Any) -> None:
        seen.append(str(args[2]))

    sa.event.listen(engine, "before_cursor_execute", listen)
    yield seen
    sa.event.remove(engine, "before_cursor_execute", listen)


def run(engine: sa.Engine, people: sa.Table, data: Any) -> dict[str, Any]:
    with engine.connect() as c:
        return RowsQuery(people, columns=COLUMNS).respond(data, c)


def table_is_intact(engine: sa.Engine, people: sa.Table) -> None:
    with engine.connect() as c:
        assert c.execute(sa.select(sa.func.count()).select_from(people)).scalar_one() == 12


def test_client_strings_never_reach_the_sql_text(
    engine: sa.Engine, people: sa.Table, sql: list[str]
) -> None:
    requests = [
        req(filter={"column": "name", "op": "eq", "value": EVIL}),
        req(filter={"column": "name", "op": "contains", "value": EVIL}),
        req(filter={"column": "name", "op": "in", "value": [EVIL, EVIL + "2"]}),
        req(filter={"op": "not", "node": {"column": "name", "op": "startsWith", "value": EVIL}}),
        req(search=EVIL),
        req(group={"by": ["dept"], "keys": [EVIL]}),
        req(
            group={"by": ["dept", "region"], "keys": [EVIL]},
            aggregate=[{"column": "salary", "fn": "sum", "as": "ZQX_alias"}],
        ),
        req(range={"after": f'["{EVIL}",1]', "limit": 2}, sort=[{"column": "name", "dir": "asc"}]),
        req(range={"before": f'["{EVIL}",1]', "limit": 2}, sort=[{"column": "name", "dir": "asc"}]),
        req(
            group={"by": ["dept"], "keys": []},
            aggregate=[{"column": "name", "fn": "first", "as": "ZQX_first"}],
            pivot={"by": ["region"], "values": [{"column": "salary", "fn": "max", "as": "ZQX_p"}]},
        ),
    ]
    for r in requests:
        res = run(engine, people, r)
        assert "errors" not in res, res
        assert all("name" not in row or row["name"] != EVIL for row in res["rows"])
    assert sql, "the listener saw no SQL"
    for statement in sql:
        assert "ZQX" not in statement, statement
    table_is_intact(engine, people)


def test_sql_in_names_is_an_unknown_column_or_key(engine: sa.Engine, people: sa.Table) -> None:
    attacks = [
        (
            req(filter={"column": "name; DROP TABLE people", "op": "eq", "value": "x"}),
            "unknown_column",
        ),
        (req(sort=[{"column": "1 OR 1=1", "dir": "asc"}]), "unknown_column"),
        (req(sort=[{"column": "name", "dir": "asc; DROP TABLE people"}]), "invalid"),
        (req(columns=["*"]), "unknown_column"),
        (req(group={"by": ['dept"--'], "keys": []}), "unknown_column"),
        (req(aggregate=[{"column": "salary", "fn": "sum) FROM people; --"}]), "invalid"),
        (req(aggregate=[{"column": "salary", "fn": "sum", "as": 'x" FROM people --'}]), "invalid"),
        (req(filter={"column": "name", "op": "LIKE", "value": "x"}), "invalid"),
        ({**BASE, "sql": "DROP TABLE people"}, "unknown_key"),
    ]
    for data, code in attacks:
        res = run(engine, people, data)
        assert code in [e["code"] for e in res["errors"]], (data, res)
    table_is_intact(engine, people)


@pytest.mark.parametrize(
    "cursor",
    [
        "%%%",
        "not json",
        "[1]",
        '["Ann", 1, 2]',
        "[1, 1]",
        '["Ann", "1"]',
        '["Ann", true]',
        '["Ann", 1e999]',
        '["Ann", NaN]',
        "[" * 2000 + "]" * 2000,
        "9" * 4000,
        '{"__proto__": 1}',
        '["x", {"a": 1}]',
    ],
)
def test_bad_cursors_are_rejected(engine: sa.Engine, people: sa.Table, cursor: str) -> None:
    for k in ("after", "before"):
        data = req(range={k: cursor, "limit": 2}, sort=[{"column": "name", "dir": "asc"}])
        res = run(engine, people, data)
        assert [e["code"] for e in res.get("errors", [])] == ["bad_cursor"], (cursor, res)


def test_a_date_cursor_must_be_a_date(engine: sa.Engine, people: sa.Table) -> None:
    sort = [{"column": "hired", "dir": "asc"}]
    for cursor in ['["yesterday", 1]', '["2020-01-01T12:00Z", 1]']:
        res = run(engine, people, req(range={"after": cursor, "limit": 2}, sort=sort))
        assert [e["code"] for e in res["errors"]] == ["bad_cursor"]


def test_huge_inputs_at_the_limits_run(engine: sa.Engine, people: sa.Table) -> None:
    values = list(range(LIMITS.max_filter_values))
    res = run(engine, people, req(filter={"column": "id", "op": "in", "value": values}))
    assert len(res["rows"]) == 12
    leaves = [
        {"column": "salary", "op": "gt", "value": i} for i in range(LIMITS.max_filter_nodes - 1)
    ]
    res = run(engine, people, req(filter={"op": "or", "nodes": leaves}))
    assert len(res["rows"]) == 10
    long = "%_\\" * (LIMITS.max_string // 3)
    res = run(engine, people, req(filter={"column": "name", "op": "contains", "value": long}))
    assert res["rows"] == []
    res = run(engine, people, req(search="%" * LIMITS.max_search))
    assert res["rows"] == []
    res = run(engine, people, req(filter={"column": "salary", "op": "gt", "value": 10**30}))
    assert res["rows"] == []


def test_a_filter_at_the_depth_limit_runs(engine: sa.Engine, people: sa.Table) -> None:
    node: Any = {"column": "name", "op": "blank"}
    for _ in range(LIMITS.max_filter_depth - 1):
        node = {"op": "not", "node": node}
    res = run(engine, people, req(filter=node))
    assert [r["id"] for r in res["rows"]] == [1, 2, 3, 4, 7, 8, 9, 10, 11, 12]
    res = run(engine, people, req(filter={"op": "not", "node": node}))
    assert [e["code"] for e in res["errors"]] == ["too_deep"]


def test_huge_bodies_fail_in_the_parser(engine: sa.Engine, people: sa.Table) -> None:
    deep: Any = {"column": "name", "op": "blank"}
    for _ in range(100_000):
        deep = {"op": "and", "nodes": [deep]}
    res = run(engine, people, req(filter=deep))
    assert [e["code"] for e in res["errors"]] == ["too_deep"]
    res = run(engine, people, req(filter={"column": "id", "op": "in", "value": [1] * 10**6}))
    assert [e["code"] for e in res["errors"]] == ["too_long"]
    many = {"op": "or", "nodes": [{"column": "id", "op": "eq", "value": 1}] * LIMITS.max_list}
    res = run(engine, people, req(filter=many))
    assert [e["code"] for e in res["errors"]] == ["too_long"]


def test_nul_never_reaches_postgres(engine: sa.Engine, people: sa.Table) -> None:
    for data in [
        req(filter={"column": "name", "op": "eq", "value": "\u0000"}),
        req(search="\u0000"),
    ]:
        assert [e["code"] for e in run(engine, people, data)["errors"]] == ["bad_string"]
