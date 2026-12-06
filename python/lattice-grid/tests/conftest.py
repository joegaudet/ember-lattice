"""Database engines for the tests.

SQLite always runs. Postgres runs when `LATTICE_TEST_POSTGRES_URL` is set, for example
`postgresql+psycopg://joegaudet@/lattice_test_py?host=/tmp`. The database name must start with
`lattice_test_py`. The tests create it and drop it. They skip when the server is not reachable.
"""

# millwork_fastapi first: it must run before fastapi_jsonapi is imported (tests/test_fastapi.py).
import millwork_fastapi  # noqa: F401

# isort: split

import os
from collections.abc import Iterator
from pathlib import Path

import pytest
import sqlalchemy as sa
from sqlalchemy.engine import make_url

DB_PREFIX = "lattice_test_py"

# The collab tests run the module that `cargo build` makes in wasm/ironcalc-wasi (ADR 0020).
os.environ.setdefault(
    "LATTICE_IRONCALC_WASM",
    str(
        Path(__file__).resolve().parents[3]
        / "wasm/ironcalc-wasi/target/wasm32-wasip1/release/ironcalc_wasi.wasm"
    ),
)


def _postgres() -> Iterator[sa.Engine]:
    raw = os.environ.get("LATTICE_TEST_POSTGRES_URL")
    if not raw:
        pytest.skip("set LATTICE_TEST_POSTGRES_URL to run the Postgres tests")
    url = make_url(raw)
    name = url.database or ""
    if not name.startswith(DB_PREFIX):
        pytest.fail(f"the test database name must start with {DB_PREFIX}")
    admin = sa.create_engine(url.set(database="postgres"), isolation_level="AUTOCOMMIT")
    try:
        with admin.connect() as c:
            c.exec_driver_sql(f'DROP DATABASE IF EXISTS "{name}"')
            # A linguistic collation, so the tests prove that sort and min/max use binary order.
            c.exec_driver_sql(
                f"CREATE DATABASE \"{name}\" TEMPLATE template0 LC_COLLATE 'en_US.UTF-8' "
                "LC_CTYPE 'en_US.UTF-8'"
            )
    except sa.exc.OperationalError as e:
        admin.dispose()
        pytest.skip(f"Postgres is not reachable: {e.orig}")
    engine = sa.create_engine(url)
    try:
        yield engine
    finally:
        engine.dispose()
        with admin.connect() as c:
            c.exec_driver_sql(f'DROP DATABASE IF EXISTS "{name}"')
        admin.dispose()


@pytest.fixture(scope="session", params=["sqlite", "postgres"])
def engine(request: pytest.FixtureRequest) -> Iterator[sa.Engine]:
    if request.param == "sqlite":
        e = sa.create_engine("sqlite://")
        yield e
        e.dispose()
    else:
        yield from _postgres()


@pytest.fixture(scope="module")
def people(engine: sa.Engine) -> sa.Table:
    """The conformance `people` table, on each database."""
    from tests.conformance import create_table, suite

    with engine.begin() as conn:
        return create_table(conn, "people", suite()["datasets"]["people"])
