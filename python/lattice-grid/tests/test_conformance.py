"""Run every case of packages/protocol/conformance/cases.v1.json on each database."""

from collections.abc import Iterator
from typing import Any

import pytest
import sqlalchemy as sa

from lattice_grid.sqlalchemy import RowsQuery
from tests.conformance import compare_response, create_table, diff, suite

SUITE = suite()


@pytest.fixture(scope="module")
def queries(engine: sa.Engine) -> Iterator[tuple[sa.Engine, dict[str, RowsQuery]]]:
    out = {}
    with engine.begin() as conn:
        for name, dataset in SUITE["datasets"].items():
            table = create_table(conn, f"conformance_{name}", dataset)
            out[name] = RowsQuery(table, columns=dataset["columns"])
    yield engine, out


@pytest.mark.parametrize("case", SUITE["cases"], ids=[c["name"] for c in SUITE["cases"]])
def test_case(case: dict[str, Any], queries: tuple[sa.Engine, dict[str, RowsQuery]]) -> None:
    engine, by_name = queries
    query = by_name[case["dataset"]]
    with engine.connect() as conn:

        def call(request: Any) -> dict[str, Any]:
            return query.respond(request, conn)

        if "error" in case:
            res = call(case["request"])
            assert "errors" in res, "the server must reject the request"
            assert case["error"] in [e["code"] for e in res["errors"]], res["errors"]
            return
        if "expected" in case:
            res = call(case["request"])
            assert "errors" not in res, res
            assert compare_response(res, case["expected"]) == []
            return
        limit = case["request"]["range"]["limit"]
        res = call(case["request"])
        problems: list[str] = []
        for i, page in enumerate(case["pages"]):
            assert "errors" not in res, res
            problems += diff(res["rows"], page, f"page {i}")
            nxt = res["cursor"].get("next")
            if i == len(case["pages"]) - 1:
                assert nxt is None, "more pages than expected"
                assert res.get("count") == case["count"]
            else:
                assert nxt is not None, f"{len(case['pages'])} pages expected, got {i + 1}"
                res = call({**case["request"], "range": {"after": nxt, "limit": limit}})
        assert problems == []
