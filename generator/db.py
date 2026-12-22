"""PostgreSQL access with psycopg 3 (no psql needed).

SQL files are split into single statements the way psql does it (quotes, dollar quotes and comments are
respected) and each statement runs in autocommit mode - like psql - so that CREATE DATABASE, explicit
BEGIN / ROLLBACK blocks and session-level temp tables behave exactly as before.
"""

from __future__ import annotations

import logging
import re
from collections.abc import Iterator
from contextlib import contextmanager
from pathlib import Path

import psycopg

from .config import Settings

_DOLLAR_TAG = re.compile(r"\$([A-Za-z_][A-Za-z0-9_]*)?\$")

# server NOTICEs (e.g. "database ... does not exist, skipping") are not errors - keep them out of the output
logging.getLogger("psycopg").setLevel(logging.WARNING)


class SqlError(RuntimeError):
    """A statement failed; carries the file / statement context."""


def split_sql(text: str) -> list[str]:
    """Split a SQL script into statements on top-level semicolons.

    Handles '...' strings (with '' escapes), "..." identifiers, $tag$...$tag$ dollar quoting,
    -- line comments and nested /* */ block comments. Empty statements are dropped.
    """
    statements: list[str] = []
    buf: list[str] = []
    i, n = 0, len(text)
    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if ch == "-" and nxt == "-":  # line comment
            j = text.find("\n", i)
            j = n if j == -1 else j
            buf.append(text[i:j])
            i = j
            continue
        if ch == "/" and nxt == "*":  # block comment (nested)
            depth, j = 1, i + 2
            while j < n and depth:
                if text.startswith("/*", j):
                    depth += 1
                    j += 2
                elif text.startswith("*/", j):
                    depth -= 1
                    j += 2
                else:
                    j += 1
            buf.append(text[i:j])
            i = j
            continue
        if ch in ("'", '"'):  # quoted literal / identifier
            j = i + 1
            while j < n:
                if text[j] == ch:
                    if j + 1 < n and text[j + 1] == ch:
                        j += 2
                        continue
                    break
                j += 1
            buf.append(text[i : j + 1])
            i = j + 1
            continue
        if ch == "$":
            m = _DOLLAR_TAG.match(text, i)
            if m and not (i > 0 and (text[i - 1].isalnum() or text[i - 1] == "_")):
                tag = m.group(0)
                end = text.find(tag, m.end())
                end = n if end == -1 else end + len(tag)
                buf.append(text[i:end])
                i = end
                continue
        if ch == ";":
            stmt = "".join(buf).strip()
            if _has_code(stmt):
                statements.append(stmt)
            buf = []
            i += 1
            continue
        buf.append(ch)
        i += 1
    stmt = "".join(buf).strip()
    if _has_code(stmt):
        statements.append(stmt)
    return statements


def _has_code(stmt: str) -> bool:
    """True if the statement contains something other than comments / whitespace."""
    no_line = re.sub(r"--[^\n]*", "", stmt)
    no_block = re.sub(r"/\*.*?\*/", "", no_line, flags=re.S)
    return bool(no_block.strip())


@contextmanager
def connect(settings: Settings, dbname: str) -> Iterator[psycopg.Connection]:
    conn = psycopg.connect(
        host=settings.host,
        port=settings.port,
        user=settings.user,
        password=settings.password,
        dbname=dbname,
        autocommit=True,
        client_encoding="UTF8",
        options="-c client_min_messages=warning",
    )
    try:
        yield conn
    finally:
        conn.close()


def run_script(conn: psycopg.Connection, sql: str, source: str = "<sql>") -> list[tuple]:
    """Execute every statement of a script; return the rows of the last statement that produced rows."""
    last_rows: list[tuple] = []
    with conn.cursor() as cur:
        for stmt in split_sql(sql):
            try:
                cur.execute(stmt, prepare=False)  # no parameters -> '%' in the SQL is not parsed
            except psycopg.Error as exc:
                first_line = stmt.strip().splitlines()[0][:120]
                raise SqlError(f"{source}: {exc.__class__.__name__}: {str(exc).strip()}\n  statement: {first_line}") from exc
            if cur.description is not None:
                last_rows = cur.fetchall()
    return last_rows


def run_file(conn: psycopg.Connection, path: Path) -> list[tuple]:
    return run_script(conn, path.read_text(encoding="utf-8-sig"), source=str(path))


def query_rows(conn: psycopg.Connection, sql: str) -> list[list[str]]:
    """Run one query and return rows as lists of strings (NULL -> ''), like psql -A -t output."""
    with conn.cursor() as cur:
        cur.execute(sql, prepare=False)
        return [["" if v is None else str(v) for v in row] for row in cur.fetchall()]
