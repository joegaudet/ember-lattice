"""The FastAPI example of the README, run with the TestClient on SQLite.

The test runs the code blocks of the "FastAPI" section in one namespace. It gives them the
names that the section takes from the app: `engine`, `people_table`, `columns` (from the
"The SQLAlchemy query" block) and the auth dependency `current_account`.
"""

import asyncio
import json
import re
from collections.abc import Iterator
from pathlib import Path
from typing import Any

import pytest
import sqlalchemy as sa
from fastapi import HTTPException, WebSocket, WebSocketException, status
from fastapi.testclient import TestClient
from starlette.requests import HTTPConnection
from starlette.websockets import WebSocketDisconnect

from lattice_grid import parse_rows_request

README = (Path(__file__).parents[1] / "README.md").read_text(encoding="utf-8")
ROWS = '@app.post("/people/rows")'
COLLAB = '@app.websocket("/collab"'

REQUEST: dict[str, Any] = {
    "v": 1,
    "range": {"start": 0, "end": 100},
    "sort": [{"column": "id", "dir": "asc"}],
    "filter": None,
    "group": {"by": [], "keys": []},
    "aggregate": [],
}
DOC: dict[str, Any] = {
    "sheets": [{"id": "s1", "name": "Sheet1", "rows": ["r1"], "cols": ["c1"], "cells": []}]
}


def code_block(marker: str) -> str:
    """The one Python code block of the README that has `marker`."""
    blocks: list[str] = re.findall(r"```python\n(.*?)```", README, flags=re.S)
    [block] = [block for block in blocks if marker in block]
    return block


def readme_columns() -> list[dict[str, Any]]:
    """The allow-list of the "The SQLAlchemy query" block."""
    block = code_block("people = RowsQuery(people_table")
    [code] = re.findall(r"^columns = \[\n.*?^\]\n", block, flags=re.S | re.M)
    names: dict[str, Any] = {}
    exec(code, names)
    columns: list[dict[str, Any]] = names["columns"]
    return columns


def current_account(conn: HTTPConnection) -> int:
    """The auth dependency of the test app: the account is in a header."""
    account = conn.headers.get("x-account")
    if account is None:
        if isinstance(conn, WebSocket):
            raise WebSocketException(code=status.WS_1008_POLICY_VIOLATION)
        raise HTTPException(status_code=401)
    return int(account)


@pytest.fixture
def names(tmp_path: Path) -> Iterator[dict[str, Any]]:
    """The namespace of the README blocks, with a SQLite file that has two accounts."""
    engine = sa.create_engine(f"sqlite:///{tmp_path / 'people.sqlite3'}")
    people = sa.Table(
        "people",
        sa.MetaData(),
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("account_id", sa.Integer, nullable=False),
        sa.Column("name", sa.String),
        sa.Column("dept", sa.String),
        sa.Column("salary", sa.Integer),
    )
    people.create(engine)
    with engine.begin() as conn:
        conn.execute(
            people.insert(),
            [
                {"id": 1, "account_id": 1, "name": "Ada", "dept": "eng", "salary": 100},
                {"id": 2, "account_id": 2, "name": "Linus", "dept": "ops", "salary": 90},
                {"id": 3, "account_id": 1, "name": "Grace", "dept": "eng", "salary": 120},
            ],
        )
    yield {
        "__name__": "readme",
        "engine": engine,
        "people_table": people,
        "columns": readme_columns(),
        "current_account": current_account,
    }
    engine.dispose()


def rows_app(names: dict[str, Any]) -> Any:
    exec(code_block(ROWS), names)
    return names["app"]


def post(names: dict[str, Any], body: bytes, account: str = "1") -> Any:
    with TestClient(rows_app(names)) as client:
        return client.post("/people/rows", content=body, headers={"x-account": account})


def test_the_route_answers_with_the_rows_of_the_account_only(names: dict[str, Any]) -> None:
    app = rows_app(names)
    with TestClient(app) as client:
        first = client.post("/people/rows", json=REQUEST, headers={"x-account": "1"})
        second = client.post("/people/rows", json=REQUEST, headers={"x-account": "2"})
        anonymous = client.post("/people/rows", json=REQUEST)
    assert first.status_code == 200
    assert [row["name"] for row in first.json()["rows"]] == ["Ada", "Grace"]
    assert all("account_id" not in row for row in first.json()["rows"])
    assert second.status_code == 200
    assert [row["name"] for row in second.json()["rows"]] == ["Linus"]
    assert anonymous.status_code == 401


def test_a_bad_request_gets_400_with_the_errors_of_the_parser(names: dict[str, Any]) -> None:
    request = {**REQUEST, "sort": [{"column": "account_id", "dir": "asc"}]}
    response = post(names, json.dumps(request).encode())
    assert response.status_code == 400
    errors = parse_rows_request(request, names["columns"]).errors
    assert errors
    assert response.json() == {"errors": [e.to_dict() for e in errors]}


def test_a_body_over_the_limit_gets_400_too_long(names: dict[str, Any]) -> None:
    exec(code_block(ROWS), names)
    limit = names["MAX_BODY"]
    assert limit == 1_000_000
    body = json.dumps(REQUEST).encode()
    response = post(names, body + b" " * (limit - len(body) + 1))
    assert response.status_code == 400
    message = f"at most {limit} bytes"
    assert response.json() == {"errors": [{"path": "", "code": "too_long", "message": message}]}
    assert post(names, body + b" " * (limit - len(body))).status_code == 200


@pytest.mark.parametrize(
    "body",
    [b"{not json", b'{"v": 1, "name": "\xff"}', b""],
    ids=["not JSON", "not UTF-8", "empty"],
)
def test_a_body_that_is_not_json_gets_400_invalid(names: dict[str, Any], body: bytes) -> None:
    response = post(names, body)
    assert response.status_code == 400
    error = {"path": "", "code": "invalid", "message": "must be JSON"}
    assert response.json() == {"errors": [error]}


def test_a_body_that_is_nested_too_deep_gets_400_too_deep(names: dict[str, Any]) -> None:
    response = post(names, b"[" * 100_000 + b"]" * 100_000)
    assert response.status_code == 400
    error = {"path": "", "code": "too_deep", "message": "JSON nesting is too deep"}
    assert response.json() == {"errors": [error]}


def collab_app(names: dict[str, Any]) -> Any:
    app = rows_app(names)
    exec(code_block(COLLAB), names)
    asyncio.run(names["collab"].server.create("d1", DOC))
    return app


def test_the_socket_joins_a_doc_of_the_collab_server(names: dict[str, Any]) -> None:
    join = {"v": 1, "type": "join", "docId": "d1", "clientId": "a", "sinceSeq": None}
    with (
        TestClient(collab_app(names)) as client,
        client.websocket_connect("/collab", headers={"x-account": "1"}) as socket,
    ):
        socket.send_text(json.dumps(join))
        snapshot = socket.receive_json()
        socket.send_text("{not json")
        reject = socket.receive_json()
    assert (snapshot["type"], snapshot["seq"]) == ("snapshot", 0)
    assert reject == {"v": 1, "type": "reject", "docId": "", "opId": None, "reason": "bad_message"}


def test_the_auth_dependency_closes_the_socket_before_the_collab_server(
    names: dict[str, Any],
) -> None:
    with (
        TestClient(collab_app(names)) as client,
        pytest.raises(WebSocketDisconnect) as closed,
        client.websocket_connect("/collab"),
    ):
        pass
    assert closed.value.code == status.WS_1008_POLICY_VIOLATION
