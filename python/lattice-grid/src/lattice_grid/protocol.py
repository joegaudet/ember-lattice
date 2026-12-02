"""The Lattice protocol, version 1: types, limits and the parser.

A port of `packages/protocol/src/{types,limits,parse}.ts`. The parser is the trust boundary of
every server. It has the same errors, paths, messages and limits as the TypeScript parser.
"""

from __future__ import annotations

import math
import re
from collections.abc import Mapping, Sequence
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from typing import Any, Literal

PROTOCOL_VERSION = 1
GROUP_COUNT_KEY = "$count"
#: The separator of the keys in a `path` column. A string key cannot contain it.
TREE_PATH_SEPARATOR = "/"

FILTER_OPS = (
    "eq",
    "ne",
    "lt",
    "lte",
    "gt",
    "gte",
    "in",
    "notIn",
    "contains",
    "startsWith",
    "endsWith",
    "blank",
    "notBlank",
    "between",
    "inRange",
)
AGGREGATE_FNS = ("sum", "avg", "min", "max", "count", "first", "last")

Scalar = str | int | float | bool
GroupKey = Scalar | None
ColumnType = Literal["string", "number", "boolean", "date"]


@dataclass(frozen=True)
class Limits:
    """Hard limits on a request. The same values as `LIMITS` in limits.ts."""

    max_filter_depth: int = 16
    max_filter_nodes: int = 256
    max_filter_values: int = 1000
    max_list: int = 1000
    max_sort: int = 16
    max_group_by: int = 16
    max_tree_depth: int = 16
    max_page: int = 10_000
    max_string: int = 1024
    max_search: int = 256
    max_cursor: int = 4096
    #: Distinct `pivot.by` value tuples in the scope. The server counts them at run time.
    max_pivot_values: int = 200
    max_errors: int = 50


LIMITS = Limits()


@dataclass(frozen=True)
class OffsetRange:
    start: int
    end: int


@dataclass(frozen=True)
class CursorRange:
    limit: int
    after: str | None = None
    before: str | None = None


@dataclass(frozen=True)
class SortItem:
    column: str
    dir: Literal["asc", "desc"]
    nulls: Literal["first", "last"] | None = None


@dataclass(frozen=True)
class Leaf:
    column: str
    op: str
    #: A scalar, a tuple of scalars (`in`, `notIn`, `between`, `inRange`), or None (`blank`).
    value: Scalar | tuple[Scalar, ...] | None = None


@dataclass(frozen=True)
class And:
    nodes: tuple[FilterNode, ...]


@dataclass(frozen=True)
class Or:
    nodes: tuple[FilterNode, ...]


@dataclass(frozen=True)
class Not:
    node: FilterNode


FilterNode = Leaf | And | Or | Not


@dataclass(frozen=True)
class Aggregate:
    column: str
    fn: str
    as_: str | None = None

    @property
    def key(self) -> str:
        """The output key: `as`, else `fn(column)`."""
        return aggregate_key(self)


@dataclass(frozen=True)
class Group:
    by: tuple[str, ...]
    keys: tuple[GroupKey, ...]


@dataclass(frozen=True)
class Pivot:
    by: tuple[str, ...]
    values: tuple[Aggregate, ...]


@dataclass(frozen=True)
class Tree:
    """One level of tree data: the path of row keys from a root to the parent row."""

    keys: tuple[Scalar, ...]


@dataclass(frozen=True)
class RowsRequest:
    range: OffsetRange | CursorRange
    sort: tuple[SortItem, ...]
    filter: FilterNode | None
    group: Group
    aggregate: tuple[Aggregate, ...]
    search: str | None = None
    pivot: Pivot | None = None
    columns: tuple[str, ...] | None = None
    count: bool | None = None
    tree: Tree | None = None
    v: int = 1


@dataclass(frozen=True)
class ProtocolIssue:
    path: str
    code: str
    message: str

    def to_dict(self) -> dict[str, str]:
        return {"path": self.path, "code": self.code, "message": self.message}


@dataclass(frozen=True)
class ParseResult:
    value: RowsRequest | None
    errors: tuple[ProtocolIssue, ...] = field(default=())

    @property
    def ok(self) -> bool:
        return self.value is not None


class ProtocolValidationError(Exception):
    """A request failed the parser, or a cursor is bad."""

    def __init__(self, errors: Sequence[ProtocolIssue]) -> None:
        self.errors = tuple(errors)
        super().__init__("; ".join(f"{e.path}: {e.code}: {e.message}" for e in self.errors))


RESERVED_NAMES = frozenset({"__proto__", "constructor", "prototype"})
_IDENTIFIER = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
_ISO_DATE = re.compile(
    r"([0-9]{4})-([0-9]{2})-([0-9]{2})"
    r"(?:T([0-9]{2}):([0-9]{2})(?::([0-9]{2})(?:\.([0-9]{1,9}))?)?(Z|[+-][0-9]{2}:[0-9]{2})?)?"
)
_MAX_SAFE = 2**53 - 1
_SURROGATE = re.compile("[\ud800-\udfff]")
_BAD_STRING = "must not contain U+0000 or a lone surrogate"


def bad_string(s: str) -> bool:
    """True when the string holds U+0000 or a lone UTF-16 surrogate. A surrogate pair is valid."""
    if "\x00" in s:
        return True
    if not _SURROGATE.search(s):
        return False
    try:
        s.encode("utf-16-le", "surrogatepass").decode("utf-16-le")
    except UnicodeDecodeError:
        return True
    return False


_SCALAR_OPS = frozenset(
    {"eq", "ne", "lt", "lte", "gt", "gte", "contains", "startsWith", "endsWith"}
)
_TEXT_OPS = frozenset({"contains", "startsWith", "endsWith"})
_ORDER_OPS = frozenset({"lt", "lte", "gt", "gte", "between"})
_MISSING: Any = object()


def aggregate_key(a: Aggregate) -> str:
    return a.as_ if a.as_ is not None else f"{a.fn}({a.column})"


def op_fits_type(op: str, type_: str) -> bool:
    if op in _TEXT_OPS:
        return type_ == "string"
    if op == "inRange":
        return type_ == "date"
    if op in _ORDER_OPS:
        return type_ != "boolean"
    return True


def aggregate_fits_type(fn: str, type_: str) -> bool:
    return type_ == "number" if fn in ("sum", "avg") else True


def utf16_len(s: str) -> int:
    """The JavaScript `length` of a string."""
    return len(s.encode("utf-16-le", "surrogatepass")) // 2


def parse_date(s: str) -> datetime | None:
    """An ISO 8601 date string as an aware UTC datetime, or None when it is not valid.

    Each field must exist on the calendar (leap years included). Hour 24 is only the end of the
    day (`24:00`, `24:00:00`, a zero fraction), which is the next midnight. The written year is
    0001 to 9999. A date-time without a zone is UTC. The time is truncated to milliseconds, as in
    JavaScript.
    """
    m = _ISO_DATE.fullmatch(s)
    if not m:
        return None
    y, mo, d, h, mi, sec, frac, zone = m.groups()
    if y == "0000":
        return None
    hour, minute, second = int(h or 0), int(mi or 0), int(sec or 0)
    ms = int((frac or "")[:3].ljust(3, "0"))
    year, month, day = int(y), int(mo), int(d)
    leap = year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
    days = 29 if month == 2 and leap else 28 if month == 2 else 30 if month in (4, 6, 9, 11) else 31
    if not (1 <= month <= 12 and 1 <= day <= days and minute < 60 and second < 60):
        return None
    if hour > 24 or (hour == 24 and (minute or second or int(frac or 0))):
        return None
    offset = 0
    if zone and zone != "Z":
        zh, zm = int(zone[1:3]), int(zone[4:6])
        if zh > 23 or zm > 59:
            return None
        offset = (zh * 60 + zm) * (-1 if zone[0] == "-" else 1)
    try:
        return datetime(int(y), int(mo), 1, tzinfo=UTC) + timedelta(
            days=int(d) - 1, hours=hour, minutes=minute - offset, seconds=second, milliseconds=ms
        )
    except OverflowError:
        # shortcut: a zone offset moves the instant out of the years that Python holds; clamp it.
        # Only rows in the first or last hours of year 0001 or 9999 can compare wrong.
        return datetime.min.replace(tzinfo=UTC) if int(y) == 1 else datetime.max.replace(tzinfo=UTC)


def json_number(x: object) -> int | float | None:
    """A finite JSON number, as JavaScript holds it. A bool is not a number."""
    if isinstance(x, bool):
        return None
    if isinstance(x, int):
        if abs(x) <= _MAX_SAFE:
            return x
        try:
            return float(x)
        except OverflowError:
            return None
    if isinstance(x, float) and math.isfinite(x):
        return x
    return None


def _safe_int(x: object) -> int | None:
    n = json_number(x)
    if n is None or abs(n) > _MAX_SAFE or (isinstance(n, float) and not n.is_integer()):
        return None
    return int(n)


def parse_rows_request(data: object, columns: Sequence[Mapping[str, Any]]) -> ParseResult:
    """Validate a request against the server allow-list. It never raises.

    On success it returns a fresh frozen `RowsRequest` that holds only known keys.
    """
    cols = {str(c["name"]): c for c in columns}
    p = _Parser(cols, any(c.get("key") is True for c in columns))
    value = p.request(data)
    if p.issues or value is None:
        return ParseResult(None, tuple(p.issues))
    return ParseResult(value)


class _Parser:
    def __init__(self, columns: dict[str, Mapping[str, Any]], has_key: bool) -> None:
        self.columns = columns
        self.has_key = has_key
        self.issues: list[ProtocolIssue] = []
        self.nodes = 0
        self.values = 0
        self.stopped = False

    def err(self, path: str, code: str, message: str) -> None:
        if len(self.issues) < LIMITS.max_errors:
            self.issues.append(ProtocolIssue(path, code, message))

    def obj(self, data: object, path: str, keys: Sequence[str]) -> dict[Any, Any] | None:
        if not isinstance(data, dict):
            self.err(path, "invalid", "must be an object")
            return None
        for k in data:
            if k not in keys:
                self.err(f"{path}.{k}" if path else str(k), "unknown_key", f'unknown key "{k}"')
        return data

    def array(self, data: object, path: str, max_: int, min_: int = 0) -> list[Any] | None:
        if not isinstance(data, list):
            self.err(path, "invalid", "must be an array")
            return None
        if len(data) > max_:
            self.err(path, "too_long", f"at most {max_} items")
            return None
        if len(data) < min_:
            self.err(path, "invalid", f"at least {min_} items")
            return None
        return data

    def string(self, data: object, path: str, max_: int) -> str | None:
        if not isinstance(data, str):
            self.err(path, "invalid", "must be a string")
            return None
        if len(data) > max_ or utf16_len(data) > max_:
            self.err(path, "too_long", f"at most {max_} characters")
            return None
        if bad_string(data):
            self.err(path, "bad_string", _BAD_STRING)
            return None
        return data

    def column(self, data: object, path: str) -> Mapping[str, Any] | None:
        name = self.string(data, path, LIMITS.max_string)
        if name is None:
            return None
        col = self.columns.get(name)
        if col is None:
            self.err(path, "unknown_column", f'unknown column "{name}"')
        return col

    def scalar(self, data: object, type_: str, path: str, nullable: bool = False) -> object:
        """A value of the column type, None for null when `nullable`, else `_MISSING`."""
        if nullable and data is None:
            return None
        value: object = _MISSING
        if type_ == "number":
            n = json_number(data)
            value = _MISSING if n is None else n
        elif (
            (type_ == "string" and isinstance(data, str))
            or (type_ == "boolean" and isinstance(data, bool))
            or (type_ == "date" and isinstance(data, str) and parse_date(data) is not None)
        ):
            value = data
        if value is _MISSING:
            self.err(path, "invalid", f"must be a {type_}")
            return _MISSING
        if isinstance(value, str) and utf16_len(value) > LIMITS.max_string:
            self.err(path, "too_long", f"at most {LIMITS.max_string} characters")
            return _MISSING
        if isinstance(value, str) and bad_string(value):
            self.err(path, "bad_string", _BAD_STRING)
            return _MISSING
        return value

    def request(self, data: object) -> RowsRequest | None:
        keys = ["v", "range", "sort", "filter", "search", "group", "aggregate", "pivot"]
        o = self.obj(data, "", [*keys, "columns", "count", "tree"])
        if o is None:
            return None
        v = o.get("v", _MISSING)
        if isinstance(v, bool) or not isinstance(v, int | float) or v != 1:
            self.err("v", "invalid", "must be 1")

        range_ = self.range(o.get("range", _MISSING))
        sort = self.sort(o.get("sort", _MISSING))
        raw_filter = o.get("filter", _MISSING)
        filter_: object = None if raw_filter is None else self.filter(raw_filter, "filter", 1)
        group = self.group(o.get("group", _MISSING))
        aggregate = self.aggregates(
            o.get("aggregate", _MISSING), "aggregate", group.by if group else ()
        )

        search = pivot = columns = count = None
        if "search" in o:
            search = self.string(o["search"], "search", LIMITS.max_search)
        if "pivot" in o:
            pivot = self.pivot(o["pivot"])
        if "columns" in o:
            items = self.array(o["columns"], "columns", LIMITS.max_list)
            if items is not None:
                found = [self.column(c, f"columns[{i}]") for i, c in enumerate(items)]
                columns = tuple(str(c["name"]) for c in found if c is not None)
        if "count" in o:
            if isinstance(o["count"], bool):
                count = o["count"]
            else:
                self.err("count", "invalid", "must be a boolean")

        tree = None
        if "tree" in o:
            flat = bool(group and group.by) or pivot is not None or bool(aggregate)
            tree = self.tree(o["tree"], flat)

        if range_ is None or sort is None or group is None or aggregate is None:
            return None
        if filter_ is _MISSING:
            return None
        assert filter_ is None or isinstance(filter_, Leaf | And | Or | Not)
        return RowsRequest(
            range=range_,
            sort=sort,
            filter=filter_,
            group=group,
            aggregate=aggregate,
            search=search,
            pivot=pivot,
            columns=columns,
            count=count,
            tree=tree,
        )

    def range(self, data: object) -> OffsetRange | CursorRange | None:
        if isinstance(data, dict) and ("start" in data or "end" in data):
            o = self.obj(data, "range", ["start", "end"])
            assert o is not None
            start, end = _safe_int(o.get("start")), _safe_int(o.get("end"))
            if start is None or start < 0 or end is None or end < start:
                self.err("range", "bad_range", "needs integers with 0 <= start <= end")
                return None
            if end - start > LIMITS.max_page:
                self.err("range", "bad_range", f"at most {LIMITS.max_page} rows")
                return None
            return OffsetRange(start, end)
        o = self.obj(data, "range", ["after", "before", "limit"])
        if o is None:
            return None
        limit = _safe_int(o.get("limit"))
        if limit is None or limit < 1 or limit > LIMITS.max_page:
            self.err("range.limit", "bad_range", f"needs an integer from 1 to {LIMITS.max_page}")
            return None
        if "after" in o and "before" in o:
            self.err("range", "bad_range", "use after or before, not both")
            return None
        if not self.has_key:
            self.err("range", "bad_range", "cursor paging needs a key column")
            return None
        cursors: dict[str, str] = {}
        for k in ("after", "before"):
            if k not in o:
                continue
            s = self.string(o[k], f"range.{k}", LIMITS.max_cursor)
            if s is None:
                return None
            cursors[k] = s
        return CursorRange(limit, cursors.get("after"), cursors.get("before"))

    def sort(self, data: object) -> tuple[SortItem, ...] | None:
        items = self.array(data, "sort", LIMITS.max_sort)
        if items is None:
            return None
        out: list[SortItem] = []
        for i, item in enumerate(items):
            path = f"sort[{i}]"
            o = self.obj(item, path, ["column", "dir", "nulls"])
            if o is None:
                continue
            col = self.column(o.get("column", _MISSING), f"{path}.column")
            if col is not None and col.get("sort") is not True:
                self.err(f"{path}.column", "not_sortable", f'cannot sort by "{col["name"]}"')
            dir_ = o.get("dir")
            if dir_ not in ("asc", "desc"):
                self.err(f"{path}.dir", "invalid", 'must be "asc" or "desc"')
            nulls = o.get("nulls")
            if "nulls" in o and nulls not in ("first", "last"):
                self.err(f"{path}.nulls", "invalid", 'must be "first" or "last"')
            if col is None or dir_ not in ("asc", "desc"):
                continue
            out.append(
                SortItem(
                    str(col["name"]),
                    "asc" if dir_ == "asc" else "desc",
                    "first" if nulls == "first" else "last" if nulls == "last" else None,
                )
            )
        return tuple(out)

    def filter(self, data: object, path: str, depth: int) -> object:
        """A `FilterNode`, or `_MISSING` on error."""
        if self.stopped:
            return _MISSING
        if depth > LIMITS.max_filter_depth:
            self.err(path, "too_deep", f"filter depth is at most {LIMITS.max_filter_depth}")
            self.stopped = True
            return _MISSING
        self.nodes += 1
        if self.nodes > LIMITS.max_filter_nodes:
            self.err("filter", "too_long", f"at most {LIMITS.max_filter_nodes} filter nodes")
            self.stopped = True
            return _MISSING
        if not isinstance(data, dict):
            self.err(path, "invalid", "must be an object")
            return _MISSING
        op = data.get("op", _MISSING)
        if op in ("and", "or") and isinstance(op, str):
            o = self.obj(data, path, ["op", "nodes"])
            assert o is not None
            nodes = self.array(o.get("nodes", _MISSING), f"{path}.nodes", LIMITS.max_list, 1)
            if nodes is None:
                return _MISSING
            out: list[FilterNode] = []
            for i, n in enumerate(nodes):
                if self.stopped:
                    break
                r = self.filter(n, f"{path}.nodes[{i}]", depth + 1)
                if isinstance(r, Leaf | And | Or | Not):
                    out.append(r)
            if len(out) != len(nodes):
                return _MISSING
            return And(tuple(out)) if op == "and" else Or(tuple(out))
        if op == "not" and isinstance(op, str):
            o = self.obj(data, path, ["op", "node"])
            assert o is not None
            r = self.filter(o.get("node", _MISSING), f"{path}.node", depth + 1)
            return Not(r) if isinstance(r, Leaf | And | Or | Not) else _MISSING
        return self.leaf(data, path)

    def leaf(self, data: dict[Any, Any], path: str) -> object:
        op = data.get("op", _MISSING)
        if not isinstance(op, str) or op not in FILTER_OPS:
            self.obj(data, path, ["column", "op", "value"])
            self.err(f"{path}.op", "invalid", "unknown op")
            return _MISSING
        no_value = op in ("blank", "notBlank")
        self.obj(data, path, ["column", "op"] if no_value else ["column", "op", "value"])
        col = self.column(data.get("column", _MISSING), f"{path}.column")
        if col is None:
            return _MISSING
        name, type_ = str(col["name"]), str(col["type"])
        if op not in (col.get("filter") or ()) or not op_fits_type(op, type_):
            self.err(f"{path}.op", "op_not_allowed", f'op "{op}" is not allowed on "{name}"')
            return _MISSING
        if no_value:
            return Leaf(name, op)
        raw = data.get("value", _MISSING)
        vpath = f"{path}.value"
        if op in _SCALAR_OPS:
            v = self.scalar(raw, type_, vpath)
            return _MISSING if v is _MISSING or v is None else Leaf(name, op, _as_scalar(v))
        min_ = 1 if op in ("in", "notIn") else 2
        items = self.array(raw, vpath, LIMITS.max_list if min_ == 1 else 2, min_)
        if items is None:
            return _MISSING
        self.values += len(items)
        if self.values > LIMITS.max_filter_values:
            self.err(vpath, "too_long", f"at most {LIMITS.max_filter_values} values in one filter")
            self.stopped = True
            return _MISSING
        values = [self.scalar(x, type_, f"{vpath}[{i}]") for i, x in enumerate(items)]
        if any(x is _MISSING or x is None for x in values):
            return _MISSING
        return Leaf(name, op, tuple(_as_scalar(x) for x in values))

    def group(self, data: object) -> Group | None:
        o = self.obj(data, "group", ["by", "keys"])
        if o is None:
            return None
        by = self.group_columns(o.get("by", _MISSING), "group.by")
        keys = self.array(o.get("keys", _MISSING), "group.keys", LIMITS.max_group_by)
        if by is None or keys is None:
            return None
        if len(keys) > len(by):
            self.err("group.keys", "too_many_keys", "keys.length must be at most by.length")
            return None
        out: list[GroupKey] = []
        for i, k in enumerate(keys):
            v = self.scalar(k, str(self.columns[by[i]]["type"]), f"group.keys[{i}]", True)
            if v is not _MISSING:
                out.append(None if v is None else _as_scalar(v))
        return Group(by, tuple(out)) if len(out) == len(keys) else None

    def group_columns(self, data: object, path: str) -> tuple[str, ...] | None:
        items = self.array(data, path, LIMITS.max_group_by)
        if items is None:
            return None
        out: list[str] = []
        for i, item in enumerate(items):
            col = self.column(item, f"{path}[{i}]")
            if col is not None and col.get("group") is not True:
                self.err(f"{path}[{i}]", "not_groupable", f'cannot group by "{col["name"]}"')
            elif col is not None:
                out.append(str(col["name"]))
        return tuple(out) if len(out) == len(items) else None

    def aggregates(
        self, data: object, path: str, taken: Sequence[str]
    ) -> tuple[Aggregate, ...] | None:
        items = self.array(data, path, LIMITS.max_list)
        if items is None:
            return None
        out: list[Aggregate] = []
        used = {*taken, GROUP_COUNT_KEY}
        for i, item in enumerate(items):
            p = f"{path}[{i}]"
            o = self.obj(item, p, ["column", "fn", "as"])
            if o is None:
                continue
            col = self.column(o.get("column", _MISSING), f"{p}.column")
            fn = o.get("fn")
            if not isinstance(fn, str) or fn not in AGGREGATE_FNS:
                self.err(f"{p}.fn", "invalid", "unknown aggregate fn")
                continue
            if col is None:
                continue
            name = str(col["name"])
            if fn not in (col.get("aggregate") or ()) or not aggregate_fits_type(
                fn, str(col["type"])
            ):
                self.err(f"{p}.fn", "aggregate_not_allowed", f'"{fn}" is not allowed on "{name}"')
                continue
            as_: str | None = None
            if "as" in o:
                raw = o["as"]
                if isinstance(raw, str) and bad_string(raw):
                    self.err(f"{p}.as", "bad_string", _BAD_STRING)
                    continue
                if (
                    not isinstance(raw, str)
                    or utf16_len(raw) > 64
                    or not _IDENTIFIER.fullmatch(raw)
                    or raw in RESERVED_NAMES
                ):
                    self.err(f"{p}.as", "invalid", "must be an identifier of at most 64 characters")
                    continue
                as_ = raw
            a = Aggregate(name, fn, as_)
            if a.key in used:
                self.err(f"{p}.as", "invalid", f'duplicate output key "{a.key}"')
                continue
            used.add(a.key)
            out.append(a)
        return tuple(out) if len(out) == len(items) else None

    def tree(self, data: object, flat: bool) -> Tree | None:
        """Tree data: the path of row keys to the parent row. Not with group, pivot or aggregate."""
        o = self.obj(data, "tree", ["keys"])
        if o is None:
            return None
        cols = self.columns.values()
        key = next((c for c in cols if c.get("key") is True), None)
        tree_col = next((c for c in cols if c.get("parent") is True or c.get("path") is True), None)
        if key is None or tree_col is None:
            self.err("tree", "invalid", "tree data needs a key column and a parent or path column")
            return None
        if flat:
            self.err("tree", "invalid", "tree data cannot have group, pivot or aggregate")
            return None
        raw = o.get("keys", _MISSING)
        if isinstance(raw, list) and len(raw) > LIMITS.max_tree_depth:
            self.err("tree.keys", "too_deep", f"tree depth is at most {LIMITS.max_tree_depth}")
            return None
        items = self.array(raw, "tree.keys", LIMITS.max_tree_depth)
        if items is None:
            return None
        out: list[Scalar] = []
        for i, k in enumerate(items):
            path = f"tree.keys[{i}]"
            v = self.scalar(k, str(key["type"]), path)
            if v is _MISSING:
                continue
            # A number key is an integer, so each port writes it in a path in the same way.
            if json_number(v) is not None:
                n = _safe_int(v)
                if n is None:
                    self.err(path, "invalid", "must be an integer")
                else:
                    out.append(n)
            elif tree_col.get("path") is True and isinstance(v, str) and TREE_PATH_SEPARATOR in v:
                self.err(path, "invalid", f'must not contain "{TREE_PATH_SEPARATOR}"')
            else:
                out.append(_as_scalar(v))
        return Tree(tuple(out)) if len(out) == len(items) else None

    def pivot(self, data: object) -> Pivot | None:
        o = self.obj(data, "pivot", ["by", "values"])
        if o is None:
            return None
        by = self.group_columns(o.get("by", _MISSING), "pivot.by")
        values = self.aggregates(o.get("values", _MISSING), "pivot.values", ())
        return Pivot(by, values) if by is not None and values is not None else None


def _as_scalar(v: object) -> Scalar:
    assert isinstance(v, str | int | float | bool)
    return v
