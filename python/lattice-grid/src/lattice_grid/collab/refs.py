"""Stored formula refs: a port of the parts of packages/formula/src/refs.ts, scan.ts and a1.ts
that the collab server needs (scan, print, to A1, shrink on delete).

The stored form names rows and columns by ID, for example ``{{s2!c1,r1:c3,r9}}``.
"""

from __future__ import annotations

import re
from collections.abc import Iterable
from dataclasses import dataclass, field, replace

_WORD = re.compile(r"[\w.$]", re.ASCII)
_ID = re.compile(r"[\w.-]+", re.ASCII)
_PART = r"(\$?)([\w.-]*),(\$?)([\w.-]*)"
_STORED = re.compile(r"\{\{(?:([\w.-]+)!)?" + _PART + "(?::" + _PART + r")?\}\}", re.ASCII)
_PLAIN_SHEET = re.compile(r"[A-Za-z_][\w.]*", re.ASCII)
_CELL_LIKE = re.compile(r"[A-Za-z]{1,3}\d+|R\d*C\d*", re.ASCII | re.IGNORECASE)
REF_ERROR = "#REF!"


@dataclass(frozen=True)
class IdPart:
    row_abs: bool = False
    col_abs: bool = False
    row: str | None = None
    col: str | None = None


@dataclass(frozen=True)
class IdRef:
    start: IdPart
    end: IdPart | None = None
    sheet: str | None = None


@dataclass(frozen=True)
class Token:
    text: str
    ref: IdRef | None = None


@dataclass
class SheetAxes:
    id: str
    name: str
    rows: list[str]
    cols: list[str]
    _row_index: dict[str, int] = field(init=False)
    _col_index: dict[str, int] = field(init=False)

    def __post_init__(self) -> None:
        self._row_index = {v: i for i, v in enumerate(self.rows)}
        self._col_index = {v: i for i, v in enumerate(self.cols)}

    def index(self, key: str, id_: str) -> int:
        """The index of a row (`key` "row") or column ID, or -1."""
        return (self._row_index if key == "row" else self._col_index).get(id_, -1)

    def ids(self, key: str) -> list[str]:
        return self.rows if key == "row" else self.cols


class RefContext:
    """The sheet axes at one moment. Make a new one after the axes change."""

    def __init__(self, sheets: Iterable[SheetAxes]) -> None:
        self.by_id = {s.id: s for s in sheets}


def _part(col_abs: str, col: str, row_abs: str, row: str) -> IdPart:
    return IdPart(row_abs=row_abs == "$", col_abs=col_abs == "$", row=row or None, col=col or None)


def scan_stored(stored: str) -> list[Token]:
    """Splits a stored formula into text and ref tokens. Refs are never in a string literal."""
    tokens: list[Token] = []
    text = ""
    i = 0
    n = len(stored)
    while i < n:
        ch = stored[i]
        if ch == '"':
            j = i + 1
            while j < n and not (stored[j] == '"' and stored[j + 1 : j + 2] != '"'):
                j += 2 if stored[j] == '"' else 1
            text += stored[i : j + 1]
            i = j + 1
            continue
        prev = stored[i - 1] if i > 0 else ""
        if not (prev and _WORD.match(prev)) and prev not in ("'", "]", "}"):
            m = _STORED.match(stored, i)
            if m:
                if text:
                    tokens.append(Token(text))
                text = ""
                g = [v or "" for v in m.groups()]
                ref = IdRef(
                    sheet=g[0] or None,
                    start=_part(g[1], g[2], g[3], g[4]),
                    end=_part(g[5], g[6], g[7], g[8]) if m.group(6) is not None else None,
                )
                tokens.append(Token(m.group(0), ref))
                i = m.end()
                continue
        # Skip the rest of a name, so that `ABCD1` or `Tax2` is never read in part.
        j = i + 1
        if _WORD.match(ch):
            while j < n and _WORD.match(stored[j]):
                j += 1
        text += stored[i:j]
        i = j
    if text:
        tokens.append(Token(text))
    return tokens


def _check_id(id_: str) -> str:
    if not _ID.fullmatch(id_):
        raise ValueError(f'Lattice: the ID "{id_}" must match /^[\\w.-]+$/')
    return id_


def print_stored(ref: IdRef) -> str:
    def part(p: IdPart) -> str:
        col = "" if p.col is None else ("$" if p.col_abs else "") + _check_id(p.col)
        row = "" if p.row is None else ("$" if p.row_abs else "") + _check_id(p.row)
        return f"{col},{row}"

    sheet = "" if ref.sheet is None else f"{_check_id(ref.sheet)}!"
    end = f":{part(ref.end)}" if ref.end else ""
    return "{{" + sheet + part(ref.start) + end + "}}"


def has_range(stored: str) -> bool:
    return any(t.ref is not None and t.ref.end is not None for t in scan_stored(stored))


def column_label(index: int) -> str:
    label = ""
    n = index + 1
    while n > 0:
        label = chr(65 + (n - 1) % 26) + label
        n = (n - 1) // 26
    return label


def quote_sheet(name: str) -> str:
    if _PLAIN_SHEET.fullmatch(name) and not _CELL_LIKE.fullmatch(name):
        return name
    return "'" + name.replace("'", "''") + "'"


def _a1_part(p: IdPart, axes: SheetAxes) -> str | None:
    col = row = ""
    if p.col is not None:
        c = axes.index("col", p.col)
        if c < 0:
            return None
        col = ("$" if p.col_abs else "") + column_label(c)
    if p.row is not None:
        r = axes.index("row", p.row)
        if r < 0:
            return None
        row = ("$" if p.row_abs else "") + str(r + 1)
    return col + row


def to_a1(stored: str, sheet_id: str, ctx: RefContext) -> str:
    """Converts a stored formula on `sheet_id` to A1 text. A lost ref prints as ``#REF!``."""
    out: list[str] = []
    for t in scan_stored(stored):
        if t.ref is None:
            out.append(t.text)
            continue
        axes = ctx.by_id.get(t.ref.sheet or sheet_id)
        start = None if axes is None else _a1_part(t.ref.start, axes)
        end = None if axes is None or t.ref.end is None else _a1_part(t.ref.end, axes)
        if axes is None or start is None or (t.ref.end and end is None):
            out.append(REF_ERROR)
            continue
        sheet = "" if t.ref.sheet is None else f"{quote_sheet(axes.name)}!"
        out.append(sheet + start + (f":{end}" if end else ""))
    return "".join(out)


def _with(part: IdPart, key: str, id_: str) -> IdPart:
    return replace(part, row=id_) if key == "row" else replace(part, col=id_)


def shrink_deleted(
    stored: str,
    sheet_id: str,
    ctx: RefContext,
    sheet: str,
    rows: Iterable[str] = (),
    cols: Iterable[str] = (),
) -> str:
    """Moves each range end that a delete removes to the nearest row or column that stays in the
    range, as Excel does. Call it with the context from before the delete."""
    deletion = {"row": set(rows), "col": set(cols)}
    out: list[str] = []
    for t in scan_stored(stored):
        ref = t.ref
        if ref is None or (ref.sheet or sheet_id) != sheet or ref.end is None:
            out.append(t.text)
            continue
        start, end = ref.start, ref.end
        axes = ctx.by_id.get(sheet)
        for key, gone in deletion.items():
            a = start.row if key == "row" else start.col
            b = end.row if key == "row" else end.col
            if not gone or axes is None or a is None or b is None:
                continue
            ids = axes.ids(key)
            lo = axes.index(key, a)
            hi = axes.index(key, b)

            def pick(
                i: int,
                step: int,
                ids: list[str] = ids,
                lo: int = lo,
                hi: int = hi,
                gone: set[str] = gone,
            ) -> str | None:
                while (i <= hi) if step > 0 else (i >= lo):
                    id_ = ids[i] if 0 <= i < len(ids) else None
                    if id_ is not None and id_ not in gone:
                        return id_
                    i += step
                return None

            if a in gone:
                picked = pick(lo, 1)
                if picked is not None:
                    start = _with(start, key, picked)
            if b in gone:
                picked = pick(hi, -1)
                if picked is not None:
                    end = _with(end, key, picked)
        out.append(print_stored(replace(ref, start=start, end=end)))
    return "".join(out)
