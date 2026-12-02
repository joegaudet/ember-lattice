"""Cross-implementation check: the Python collab server gives the outputs of the Node server.

`fixtures/collab.json` comes from `fixtures/collab_fixture.mjs` (the Node server source with
IronCalc). Make it again after a change to the Node collab server.
"""

import asyncio
import json
from pathlib import Path
from typing import Any

import pytest

from lattice_grid.collab import Connection, DocServer, Json, MemoryStore, parse_client_message
from lattice_grid.collab.ironcalc import IronCalcEngine

FIXTURE = json.loads((Path(__file__).parent / "fixtures" / "collab.json").read_text("utf-8"))


def canon(x: Any) -> Any:
    """A form that compares bool and int strictly, sees 2 and 2.0 as equal and sorts the
    changes (the two engines list the changed cells in a different order)."""
    if isinstance(x, float) and x.is_integer():
        return int(x)
    if isinstance(x, list):
        return [canon(v) for v in x]
    if isinstance(x, dict):
        out = {k: canon(v) for k, v in x.items()}
        if isinstance(out.get("changes"), list):
            out["changes"] = sorted(out["changes"], key=lambda c: (c["sheet"], c["row"], c["col"]))
        return out
    return x


def text(x: Any) -> str:
    return json.dumps(canon(x), sort_keys=True, indent=1)


async def play(scenario: Json) -> list[Json]:
    store = MemoryStore()

    def make() -> DocServer:
        return DocServer(
            store=store, engine=IronCalcEngine, snapshot_every=scenario.get("snapshotEvery", 100)
        )

    server = make()
    await server.create("d1", scenario["doc"])
    log: list[Json] = []
    conns: dict[str, Connection] = {}

    def conn(name: str) -> Connection:
        if name not in conns:
            conns[name] = server.connect(lambda m: log.append({"to": name, "message": m}))
        return conns[name]

    for step in scenario["steps"]:
        if "send" in step:
            await conn(step["client"]).receive(step["send"])
        elif step.get("close"):
            conn(step["client"]).close()
            del conns[step["client"]]
        elif step.get("restart"):
            server = make()
            conns = {}
        elif step.get("snapshot"):
            log.append({"snapshot": await server.snapshot("d1")})
        elif "docAt" in step:
            log.append({"docAt": await server.doc_at("d1", step["docAt"])})
        elif step.get("history"):
            log.append({"history": await server.history("d1")})
    return log


@pytest.mark.parametrize("case", FIXTURE["parse"], ids=[c["name"] for c in FIXTURE["parse"]])
def test_the_parser_gives_the_node_result(case: Json) -> None:
    assert text(parse_client_message(case["input"]).to_dict()) == text(case["output"])


@pytest.mark.parametrize(
    "scenario", FIXTURE["scenarios"], ids=[s["name"] for s in FIXTURE["scenarios"]]
)
def test_the_server_gives_the_node_outputs(scenario: Json) -> None:
    got = asyncio.run(play(scenario))
    assert text(got) == text(scenario["expected"])
