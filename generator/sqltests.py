"""Run the SQL tests in tests/ (port of scripts/run-tests.ps1).

* tests/00_structure_checks.sql in every database: every row must have ok = true
* behavioural smoke tests (cbs, pay, los): must return a row containing 'PASSED'
"""

from __future__ import annotations

from . import db
from .config import SOURCE_DATABASES, TESTS_ROOT, Settings

SMOKE_TESTS = [("cbs_db", "cbs_smoke_test.sql"), ("pay_db", "pay_smoke_test.sql"), ("los_db", "los_smoke_test.sql")]


def run_structure_checks(settings: Settings, log=print) -> int:
    failed = 0
    sql_file = TESTS_ROOT / "00_structure_checks.sql"
    for name in SOURCE_DATABASES:
        try:
            with db.connect(settings, name) as conn:
                rows = db.run_file(conn, sql_file)
        except db.SqlError as exc:
            failed += 1
            log(f"FAIL structure {name}\n  {exc}")
            continue
        bad = [r for r in rows if r[4] is not True]
        tables = rows[0][1] if rows else "?"
        if bad:
            failed += 1
            log(f"FAIL structure {name}")
            for r in rows:
                log(f"  {' | '.join(str(v) for v in r)}")
        else:
            log(f"PASS structure {name} ({tables} tables)")
    return failed


def run_smoke_tests(settings: Settings, log=print) -> int:
    failed = 0
    for name, file_name in SMOKE_TESTS:
        try:
            with db.connect(settings, name) as conn:
                rows = db.run_file(conn, TESTS_ROOT / file_name)
        except db.SqlError as exc:
            failed += 1
            log(f"FAIL {file_name}\n  {exc}")
            continue
        if any("PASSED" in str(v) for r in rows for v in r):
            log(f"PASS {file_name}")
        else:
            failed += 1
            log(f"FAIL {file_name}: no PASSED row returned")
    return failed
