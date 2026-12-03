"""Stops a sdist or wheel build that does not have the IronCalc module (ADR 0020).

An editable install (``pip install -e .``) does not need the file: the tests give the path in
``LATTICE_IRONCALC_WASM``.
"""

from pathlib import Path
from typing import Any

from hatchling.builders.hooks.plugin.interface import BuildHookInterface

WASM = "src/lattice_grid/collab/ironcalc.wasm"


class CustomBuildHook(BuildHookInterface):
    def initialize(self, version: str, build_data: dict[str, Any]) -> None:
        if version == "editable" or (Path(self.root) / WASM).is_file():
            return
        raise FileNotFoundError(
            f"lattice-grid: {WASM} is missing. Run `cargo build --release --target "
            "wasm32-wasip1` in wasm/ironcalc-wasi and copy "
            f"target/wasm32-wasip1/release/ironcalc_wasi.wasm to {WASM}."
        )
