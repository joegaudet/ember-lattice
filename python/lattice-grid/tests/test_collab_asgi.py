"""The ASGI WebSocket handler, without a transport: a port of socket.test.ts."""

import asyncio
import json
from collections.abc import MutableMapping
from typing import Any

from lattice_grid.collab import DocServer, Json, MemoryStore
from lattice_grid.collab.asgi import CollabWebSocket
from lattice_grid.collab.ironcalc import IronCalcEngine


class FakeSocket:
    """An ASGI WebSocket peer: it feeds the events and keeps what the app sends."""

    def __init__(self) -> None:
        self.inbox: asyncio.Queue[dict[str, Any]] = asyncio.Queue()
        self.sent: list[MutableMapping[str, Any]] = []
        self.got = asyncio.Event()

    def text(self, data: Any) -> None:
        raw = data if isinstance(data, str) else json.dumps(data)
        self.inbox.put_nowait({"type": "websocket.receive", "text": raw})

    async def receive(self) -> MutableMapping[str, Any]:
        return await self.inbox.get()

    async def send(self, event: MutableMapping[str, Any]) -> None:
        self.sent.append(event)
        self.got.set()

    def messages(self) -> list[Json]:
        return [json.loads(e["text"]) for e in self.sent if e["type"] == "websocket.send"]

    async def wait_for(self, n: int) -> list[Json]:
        while len(self.messages()) < n:
            self.got.clear()
            await asyncio.wait_for(self.got.wait(), 5)
        return self.messages()


def test_serves_the_collab_messages_over_a_websocket_with_a_size_limit() -> None:
    async def go() -> None:
        server = DocServer(store=MemoryStore(), engine=IronCalcEngine)
        await server.create(
            "d1",
            {
                "sheets": [
                    {"id": "s1", "name": "Sheet1", "rows": ["r1"], "cols": ["c1"], "cells": []}
                ]
            },
        )
        app = CollabWebSocket(server, max_bytes=1000)
        ws = FakeSocket()
        ws.inbox.put_nowait({"type": "websocket.connect"})
        running = asyncio.ensure_future(app({"type": "websocket"}, ws.receive, ws.send))
        ws.text({"v": 1, "type": "join", "docId": "d1", "clientId": "a", "sinceSeq": None})
        got = await ws.wait_for(1)
        assert ws.sent[0] == {"type": "websocket.accept"}
        assert (got[0]["type"], got[0]["seq"]) == ("snapshot", 0)
        ws.text("{not json")
        ws.text('{"v": NaN}')
        ws.text(json.dumps({"pad": "x" * 2000}))
        got = await ws.wait_for(4)
        reject = {"v": 1, "type": "reject", "docId": "", "opId": None}
        assert got[1:4] == [
            {**reject, "reason": "bad_message"},
            {**reject, "reason": "bad_message"},
            {**reject, "reason": "too_large"},
        ]
        op = {"type": "setCell", "sheet": "s1", "row": "r1", "col": "c1", "value": 4}
        submit = {
            "v": 1,
            "type": "submit",
            "docId": "d1",
            "clientId": "a",
            "opId": "a1",
            "baseSeq": 0,
        }
        ws.inbox.put_nowait(
            {"type": "websocket.receive", "bytes": json.dumps({**submit, "ops": [op]}).encode()}
        )
        got = await ws.wait_for(5)
        assert (got[4]["type"], got[4]["seq"], got[4]["ops"]) == ("ops", 1, [op])
        ws.inbox.put_nowait({"type": "websocket.disconnect", "code": 1000})
        await asyncio.wait_for(running, 5)

        # A reconnect sends join and the waiting submits at once.
        again = FakeSocket()
        again.inbox.put_nowait({"type": "websocket.connect"})
        again.text({"v": 1, "type": "join", "docId": "d1", "clientId": "a", "sinceSeq": 1})
        op2 = {**op, "value": 5}
        again.text({**submit, "opId": "a2", "baseSeq": 1, "ops": [op2]})
        running = asyncio.ensure_future(app({"type": "websocket"}, again.receive, again.send))
        got = await again.wait_for(1)
        assert len(got) == 1
        assert (got[0]["type"], got[0]["seq"], got[0]["ops"]) == ("ops", 2, [op2])
        again.inbox.put_nowait({"type": "websocket.disconnect", "code": 1000})
        await asyncio.wait_for(running, 5)
        assert (await server.snapshot("d1"))["seq"] == 2

    asyncio.run(go())


def test_closes_a_scope_that_is_not_a_websocket() -> None:
    async def go() -> None:
        server = DocServer(store=MemoryStore(), engine=IronCalcEngine)
        ws = FakeSocket()
        try:
            await CollabWebSocket(server)({"type": "http"}, ws.receive, ws.send)
        except ValueError as e:
            assert "websocket" in str(e)
        else:
            raise AssertionError("no error")

    asyncio.run(go())
