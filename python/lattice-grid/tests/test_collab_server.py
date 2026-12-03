"""The doc server: a port of packages/server/tests/collab/server.test.ts."""

import asyncio
from collections.abc import Callable, Coroutine
from dataclasses import dataclass, field
from typing import Any

import pytest

from lattice_grid.collab import Connection, DocServer, Json, MemoryStore
from lattice_grid.collab.ironcalc import IronCalcEngine


def run(fn: Callable[[], Coroutine[Any, Any, None]]) -> None:
    asyncio.run(fn())


def doc() -> Json:
    return {
        "sheets": [
            {
                "id": "s1",
                "name": "Sheet1",
                "rows": ["r1", "r2", "r3", "r4"],
                "cols": ["c1", "c2"],
                "cells": [
                    {"row": "r1", "col": "c1", "value": 2},
                    {"row": "r2", "col": "c1", "value": 3},
                    {"row": "r4", "col": "c1", "formula": "=SUM({{c1,r1:c1,r3}})"},
                ],
            }
        ]
    }


@dataclass
class Client:
    inbox: list[Json]
    conn: Connection
    client_id: str
    n: int = 0

    async def submit(self, ops: list[Json], base_seq: int = 0, op_id: str | None = None) -> None:
        self.n += 1
        await self.conn.receive(
            {
                "v": 1,
                "type": "submit",
                "docId": "d1",
                "clientId": self.client_id,
                "opId": op_id or f"{self.client_id}-{self.n}",
                "baseSeq": base_seq,
                "ops": ops,
            }
        )


@dataclass
class Setup:
    store: MemoryStore
    server: DocServer
    clients: list[Client] = field(default_factory=list)

    async def client(self, client_id: str, since_seq: int | None = 0) -> Client:
        inbox: list[Json] = []
        conn = self.server.connect(inbox.append)
        await conn.receive(
            {"v": 1, "type": "join", "docId": "d1", "clientId": client_id, "sinceSeq": since_seq}
        )
        return Client(inbox, conn, client_id)


async def setup(snapshot_every: int = 100) -> Setup:
    store = MemoryStore()
    server = DocServer(store=store, engine=IronCalcEngine, snapshot_every=snapshot_every)
    await server.create("d1", doc())
    return Setup(store, server)


def put(row: str, col: str, value: Any) -> Json:
    return {"type": "setCell", "sheet": "s1", "row": row, "col": col, "value": value}


def cell_of(d: Json, row: str, col: str) -> Json | None:
    cells: list[Json] = d["sheets"][0]["cells"]
    return next((c for c in cells if c["row"] == row and c["col"] == col), None)


def computed(d: Json, row: str, col: str) -> Any:
    c = cell_of(d, row, col)
    return None if c is None else c.get("computed")


def test_sends_a_snapshot_with_computed_values_on_join() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a", None)
        assert len(a.inbox) == 1
        snap = a.inbox[0]
        assert snap["type"] == "snapshot"
        assert snap["seq"] == 0
        assert computed(snap["doc"], "r4", "c1") == 5

    run(go)


def test_orders_submits_recalcs_and_sends_the_ops_to_every_client() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        b = await s.client("b")
        await a.submit([put("r3", "c1", 10)])
        for inbox in (a.inbox, b.inbox):
            last = inbox[-1]
            assert last["type"] == "ops"
            assert (last["seq"], last["clientId"], last["opId"]) == (1, "a", "a-1")
            assert last["ops"] == [put("r3", "c1", 10)]
            assert {"sheet": "s1", "row": "r4", "col": "c1", "value": 15} in last["changes"]

    run(go)


def test_keeps_the_engine_value_of_a_formula_cell_that_a_batch_first_set_to_a_plain_value() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        formula = {
            "type": "setCell",
            "sheet": "s1",
            "row": "r3",
            "col": "c2",
            "formula": "={{c1,r1}}*2",
        }
        await a.submit([formula])
        await a.submit([put("r3", "c2", 9), formula], 1)
        assert computed((await s.server.snapshot("d1"))["doc"], "r3", "c2") == 4
        assert computed(await s.server.doc_at("d1", 2), "r3", "c2") == 4

    run(go)


def test_keeps_the_last_write_to_one_cell_in_server_order() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        b = await s.client("b")
        await b.submit([put("r1", "c2", 1)], 0)
        await a.submit([put("r1", "c2", 2)], 0)
        c = cell_of((await s.server.snapshot("d1"))["doc"], "r1", "c2")
        assert c is not None
        assert c["value"] == 2

    run(go)


def test_drops_an_edit_to_a_deleted_row_and_rejects_a_submit_with_no_op_left() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        b = await s.client("b")
        await a.submit([{"type": "deleteRows", "sheet": "s1", "ids": ["r2"]}])
        await b.submit([put("r2", "c2", 7), put("r1", "c2", 8)], 0)
        assert b.inbox[-1]["type"] == "ops"
        assert b.inbox[-1]["seq"] == 2
        assert b.inbox[-1]["ops"] == [put("r1", "c2", 8)]
        await b.submit([put("r2", "c2", 9)], 0)
        assert b.inbox[-1] == {
            "v": 1,
            "type": "reject",
            "docId": "d1",
            "opId": "b-2",
            "reason": "conflict",
        }
        assert (await s.server.snapshot("d1"))["seq"] == 2

    run(go)


def test_moves_a_late_insert_before_a_deleted_row_and_late_range_ends_to_live_rows() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        b = await s.client("b")
        await a.submit([{"type": "deleteRows", "sheet": "s1", "ids": ["r2", "r3"]}])
        merge = {
            "type": "merge",
            "range": {
                "sheet": "s1",
                "start": {"row": "r2", "col": "c1"},
                "end": {"row": "r4", "col": "c2"},
            },
        }
        await b.submit(
            [
                {"type": "insertRows", "sheet": "s1", "ids": ["n1"], "before": "r3"},
                {
                    "type": "setCell",
                    "sheet": "s1",
                    "row": "r1",
                    "col": "c2",
                    "formula": "=SUM({{c1,r1:c1,r3}})",
                },
                merge,
            ],
            0,
        )
        ops = b.inbox[-1]["ops"]
        assert ops[0]["before"] == "r4"
        assert ops[1]["formula"] == "=SUM({{c1,r1:c1,r1}})"
        assert ops[2]["range"]["start"] == {"row": "n1", "col": "c1"}
        assert ops[2]["range"]["end"] == {"row": "r4", "col": "c2"}
        snap = await s.server.snapshot("d1")
        assert snap["doc"]["sheets"][0]["rows"] == ["r1", "n1", "r4"]
        assert len(snap["doc"]["sheets"][0]["merges"]) == 1

    run(go)


def test_the_same_id_rules_as_the_node_server() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        # A known row ID (live or deleted) cannot come back; a duplicate ID drops the insert.
        await a.submit([{"type": "deleteRows", "sheet": "s1", "ids": ["r3"]}])
        for ids in (["r3"], ["r1"], ["n1", "n1"]):
            await a.submit([{"type": "insertRows", "sheet": "s1", "ids": ids, "before": None}], 1)
            assert a.inbox[-1]["reason"] == "conflict"
        # A removed sheet ID cannot come back, and a sheet name is unique without case.
        add = {"type": "addSheet", "id": "s2", "name": "Data", "rows": ["q1"], "cols": ["k1"]}
        await a.submit([add], 1)
        assert a.inbox[-1]["type"] == "ops"
        await a.submit(
            [{"type": "addSheet", "id": "s3", "name": "DATA", "rows": ["q1"], "cols": ["k1"]}], 2
        )
        assert a.inbox[-1]["reason"] == "conflict"
        await a.submit([{"type": "removeSheet", "id": "s2"}], 2)
        await a.submit([add], 3)
        assert a.inbox[-1]["reason"] == "conflict"
        # The last sheet cannot go.
        await a.submit([{"type": "removeSheet", "id": "s1"}], 3)
        assert a.inbox[-1]["reason"] == "conflict"

    run(go)


def test_runs_the_messages_of_one_link_in_order_also_when_the_transport_does_not_wait() -> None:
    async def go() -> None:
        s = await setup()
        inbox: list[Json] = []
        conn = s.server.connect(inbox.append)
        conn.receive({"v": 1, "type": "join", "docId": "d1", "clientId": "a", "sinceSeq": 0})
        await conn.receive(
            {
                "v": 1,
                "type": "submit",
                "docId": "d1",
                "clientId": "a",
                "opId": "a1",
                "baseSeq": 0,
                "ops": [put("r1", "c2", 1)],
            }
        )
        assert [m["type"] for m in inbox] == ["ops"]

    run(go)


def test_keeps_the_model_equal_to_the_log_when_the_engine_fails_on_an_op() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        await a.submit([{"type": "setName", "name": "Bad", "ref": "(((("}])
        assert a.inbox[-1]["type"] == "reject"
        assert (a.inbox[-1]["opId"], a.inbox[-1]["reason"]) == ("a-1", "invalid")
        bad = {"type": "setCell", "sheet": "s1", "row": "r1", "col": "c2", "formula": "=(((("}
        await a.submit([bad])
        assert (a.inbox[-1]["type"], a.inbox[-1]["seq"]) == ("ops", 1)
        await a.submit([put("r3", "c1", 10)])
        snap = await s.server.snapshot("d1")
        assert snap["doc"] == await s.server.doc_at("d1", snap["seq"])
        assert computed(snap["doc"], "r4", "c1") == 15

    run(go)


def test_rejects_a_bad_message_a_submit_before_join_and_a_spoofed_client_id() -> None:
    async def go() -> None:
        s = await setup()
        inbox: list[Json] = []
        conn = s.server.connect(inbox.append)
        await conn.receive({"v": 1, "type": "nope"})
        submit = {
            "v": 1,
            "type": "submit",
            "docId": "d1",
            "clientId": "x",
            "opId": "x1",
            "baseSeq": 0,
            "ops": [],
        }
        await conn.receive(submit)
        a = await s.client("a")
        await a.conn.receive({**submit, "clientId": "b", "opId": "b1"})
        assert [m["reason"] for m in inbox] == ["bad_message", "not_joined"]
        assert inbox[0] == {
            "v": 1,
            "type": "reject",
            "docId": "",
            "opId": None,
            "reason": "bad_message",
        }
        assert a.inbox[-1]["reason"] == "not_joined"
        unknown = s.server.connect(inbox.append)
        await unknown.receive(
            {"v": 1, "type": "join", "docId": "nope", "clientId": "a", "sinceSeq": None}
        )
        assert inbox[-1]["reason"] == "unknown_doc"

    run(go)


def test_applies_a_resent_submit_once_and_acks_it_again_catch_up_sends_the_missed_ops() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        await a.submit([put("r1", "c2", 1)], 0, "a-x")
        await a.submit([put("r1", "c2", 2)], 0, "a-y")
        a.conn.close()
        again = await s.client("a", 1)
        assert [m["seq"] for m in again.inbox if m["type"] == "ops"] == [2]
        assert len(again.inbox) == 1
        await again.submit([put("r1", "c2", 2)], 1, "a-y")
        assert again.inbox[-1] == {"v": 1, "type": "ack", "docId": "d1", "opId": "a-y", "seq": 2}

    run(go)


def test_takes_a_snapshot_every_n_ops_and_rebuilds_the_doc_at_any_seq_from_the_log() -> None:
    async def go() -> None:
        s = await setup(2)
        a = await s.client("a")
        for i in range(1, 6):
            await a.submit([put("r1", "c2", i)], i - 1)
        snap0 = await s.store.snapshot("d1")
        assert snap0 is not None
        assert snap0["seq"] == 4
        assert [e["seq"] for e in await s.server.history("d1")] == [1, 2, 3, 4, 5]
        at3 = cell_of(await s.server.doc_at("d1", 3), "r1", "c2")
        assert at3 is not None
        assert at3["value"] == 3
        assert cell_of(await s.server.doc_at("d1", 0), "r1", "c2") is None
        # A new server on the same store loads the snapshot and the log after it, and still
        # applies a resend once.
        second = DocServer(store=s.store, engine=IronCalcEngine)
        snap = await second.snapshot("d1")
        assert snap["seq"] == 5
        assert computed(snap["doc"], "r1", "c2") == 5
        inbox: list[Json] = []
        conn = second.connect(inbox.append)
        await conn.receive({"v": 1, "type": "join", "docId": "d1", "clientId": "a", "sinceSeq": 5})
        await conn.receive(
            {
                "v": 1,
                "type": "submit",
                "docId": "d1",
                "clientId": "a",
                "opId": "a-1",
                "baseSeq": 0,
                "ops": [],
            }
        )
        assert inbox[-1] == {"v": 1, "type": "ack", "docId": "d1", "opId": "a-1", "seq": 1}

    run(go)


def test_sends_presence_to_the_other_clients_and_a_leave_on_close() -> None:
    async def go() -> None:
        s = await setup()
        a = await s.client("a")
        b = await s.client("b")
        cursor = {"sheet": "s1", "row": "r1", "col": "c1"}
        await a.conn.receive(
            {
                "v": 1,
                "type": "presence",
                "docId": "d1",
                "cursor": cursor,
                "selection": None,
                "editing": cursor,
            }
        )
        assert b.inbox[-1] == {
            "v": 1,
            "type": "presence",
            "docId": "d1",
            "clientId": "a",
            "name": "a",
            "cursor": cursor,
            "selection": None,
            "editing": cursor,
        }
        assert not any(m["type"] == "presence" for m in a.inbox)
        c = await s.client("c")
        assert next(m for m in c.inbox if m["type"] == "presence")["clientId"] == "a"
        a.conn.close()
        assert b.inbox[-1] == {"v": 1, "type": "leave", "docId": "d1", "clientId": "a"}

    run(go)


def test_the_memory_store_keeps_copies() -> None:
    async def go() -> None:
        store = MemoryStore()
        entry: Json = {"seq": 1, "clientId": "a", "opId": "o", "ops": [], "changes": []}
        await store.append("d", entry)
        entry["ops"].append("x")
        assert (await store.entries("d", 0))[0]["ops"] == []
        await store.save_snapshot("d", {"seq": 3, "doc": {"sheets": []}, "axes": {}})
        await store.save_snapshot("d", {"seq": 1, "doc": {"sheets": []}, "axes": {}})
        found = await store.snapshot("d", 2)
        assert found is not None
        assert found["seq"] == 1
        assert await store.snapshot("nope") is None
        assert await store.entries("d", 0, 0) == []

    run(go)


def test_runs_the_messages_of_one_link_in_order_when_the_transport_does_not_wait() -> None:
    async def go() -> None:
        s = await setup()
        inbox: list[Json] = []
        conn = s.server.connect(inbox.append)
        join = {"v": 1, "type": "join", "docId": "d1", "clientId": "a", "sinceSeq": None}
        submit = {
            "v": 1,
            "type": "submit",
            "docId": "d1",
            "clientId": "a",
            "opId": "a1",
            "baseSeq": 0,
            "ops": [put("r3", "c1", 10)],
        }
        pending = [conn.receive(join), conn.receive(submit)]
        await asyncio.gather(*pending)
        assert [m["type"] for m in inbox] == ["snapshot", "ops"]

    run(go)


def test_snapshot_of_an_unknown_doc_raises() -> None:
    async def go() -> None:
        s = await setup()
        with pytest.raises(LookupError):
            await s.server.snapshot("nope")
        with pytest.raises(LookupError):
            await s.server.doc_at("nope", 0)

    run(go)


def test_the_engine_reads_numbers_as_node_does_with_15_digits() -> None:
    engine = IronCalcEngine()
    values = engine.load(
        {
            "sheets": [
                {
                    "id": "s1",
                    "name": "Sheet1",
                    "rows": ["r1", "r2", "r3", "r4", "r5", "r6"],
                    "cols": ["c1"],
                    "cells": [
                        {"row": "r1", "col": "c1", "formula": "=1/3"},
                        {"row": "r2", "col": "c1", "formula": "=1/0"},
                        {"row": "r3", "col": "c1", "value": "#N/A"},
                        {"row": "r4", "col": "c1", "value": {"error": "#N/A"}},
                        {"row": "r5", "col": "c1", "value": True},
                        {"row": "r6", "col": "c1", "formula": "=2*3"},
                    ],
                }
            ]
        }
    )
    got = {v["row"]: v["value"] for v in values}
    assert got == {
        "r1": 0.333333333333333,
        "r2": {"error": "#DIV/0!"},
        "r3": "#N/A",
        "r4": {"error": "#N/A"},
        "r5": True,
        "r6": 6,
    }
    assert type(got["r6"]) is int
