"""Catalogue queries used by the document generators (same SQL as the former generate-docs.ps1).

Every query returns rows as lists of strings (NULL -> ''), so the generators work on exactly the values the
PowerShell version read from `psql -A -t`.
"""

from __future__ import annotations

from dataclasses import dataclass, field

from . import db
from .config import Settings

Q_TABLES = r"""
SELECT c.relname, coalesce(obj_description(c.oid, 'pg_class'), ''),
       CASE WHEN c.relname LIKE 'lkp\_%' THEN 'L' ELSE 'T' END, CASE WHEN c.relkind = 'p' THEN 'Y' ELSE 'N' END,
       coalesce((SELECT string_agg(a.attname, ',' ORDER BY k.ord) FROM pg_constraint p
                 CROSS JOIN LATERAL unnest(p.conkey) WITH ORDINALITY k(attnum, ord)
                 JOIN pg_attribute a ON a.attrelid = p.conrelid AND a.attnum = k.attnum
                 WHERE p.conrelid = c.oid AND p.contype = 'p'), ''),
       coalesce(pg_get_partkeydef(c.oid), '')
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'core' AND c.relkind IN ('r','p') AND NOT c.relispartition
ORDER BY c.oid
"""

Q_COLUMNS = r"""
WITH tbl AS (SELECT c.oid, c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
             WHERE n.nspname = 'core' AND c.relkind IN ('r','p') AND NOT c.relispartition)
SELECT t.relname, a.attnum, a.attname, format_type(a.atttypid, a.atttypmod),
       CASE WHEN a.attnotnull THEN 'Y' ELSE 'N' END,
       CASE WHEN EXISTS (SELECT 1 FROM pg_constraint p WHERE p.conrelid = t.oid AND p.contype = 'p' AND a.attnum = ANY (p.conkey)) THEN 'Y' ELSE 'N' END,
       CASE WHEN EXISTS (SELECT 1 FROM pg_constraint u WHERE u.conrelid = t.oid AND u.contype = 'u' AND u.conkey = ARRAY[a.attnum])
              OR EXISTS (SELECT 1 FROM pg_index i WHERE i.indrelid = t.oid AND i.indisunique AND NOT i.indisprimary
                         AND i.indnatts = 1 AND i.indkey[0] = a.attnum AND i.indexprs IS NULL
                         AND (i.indpred IS NULL OR pg_get_expr(i.indpred, i.indrelid) IN ('(NOT is_deleted)', '((' || quote_ident(a.attname) || ' IS NOT NULL) AND (NOT is_deleted))'))) THEN 'Y' ELSE 'N' END,
       coalesce((SELECT string_agg(pc.relname || '.' || pa.attname, ',') FROM pg_constraint f
                 JOIN pg_class pc ON pc.oid = f.confrelid
                 JOIN pg_attribute pa ON pa.attrelid = f.confrelid AND pa.attnum = f.confkey[1]
                 WHERE f.conrelid = t.oid AND f.contype = 'f' AND f.conkey = ARRAY[a.attnum]), ''),
       coalesce(col_description(t.oid, a.attnum), ''),
       CASE WHEN a.attgenerated <> '' THEN 'Y' ELSE 'N' END,
       CASE WHEN a.attidentity <> '' THEN 'Y' ELSE 'N' END,
       coalesce((SELECT pg_get_expr(d.adbin, d.adrelid) FROM pg_attrdef d WHERE d.adrelid = t.oid AND d.adnum = a.attnum), '')
FROM tbl t JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY t.oid, a.attnum
"""

Q_FKS = r"""
SELECT ch.relname, pa.relname, f.conname,
       CASE WHEN bool_and(a.attnotnull) THEN 'Y' ELSE 'N' END,
       CASE WHEN EXISTS (SELECT 1 FROM pg_constraint p WHERE p.conrelid = f.conrelid AND p.contype = 'p' AND p.conkey = f.conkey) THEN 'Y' ELSE 'N' END,
       string_agg(a.attname, ', ' ORDER BY a.attnum),
       (SELECT string_agg(pat.attname, ', ') FROM pg_attribute pat WHERE pat.attrelid = f.confrelid AND pat.attnum = ANY (f.confkey))
FROM pg_constraint f
JOIN pg_class ch ON ch.oid = f.conrelid
JOIN pg_class pa ON pa.oid = f.confrelid
JOIN pg_namespace n ON n.oid = ch.relnamespace
JOIN pg_attribute a ON a.attrelid = f.conrelid AND a.attnum = ANY (f.conkey)
WHERE f.contype = 'f' AND n.nspname = 'core' AND NOT ch.relispartition
GROUP BY ch.relname, pa.relname, f.conname, f.conrelid, f.conkey, f.confrelid, f.confkey, ch.oid
ORDER BY ch.oid, f.conname
"""

Q_CHECKS = r"""
SELECT c.relname, k.conname, pg_get_constraintdef(k.oid),
       (SELECT string_agg(a.attname, ',') FROM pg_attribute a WHERE a.attrelid = k.conrelid AND a.attnum = ANY (k.conkey))
FROM pg_constraint k JOIN pg_class c ON c.oid = k.conrelid JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'core' AND k.contype = 'c' AND NOT c.relispartition
ORDER BY c.oid, k.conname
"""

Q_INDEXES = r"""
SELECT t.relname, i.relname, CASE WHEN x.indisunique THEN 'Y' ELSE 'N' END, pg_get_indexdef(x.indexrelid)
FROM pg_index x JOIN pg_class i ON i.oid = x.indexrelid JOIN pg_class t ON t.oid = x.indrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname = 'core' AND NOT t.relispartition AND NOT x.indisprimary
ORDER BY t.oid, i.relname
"""


@dataclass
class DbCatalog:
    """Catalogue rows of one database. Column layout per row matches the SELECT lists above."""

    name: str
    tables: list[list[str]] = field(default_factory=list)       # relname, comment, L|T, partitioned Y|N, pk cols, partkeydef
    columns: list[list[str]] = field(default_factory=list)      # relname, attnum, attname, type, notnull, pk, uk, fk, comment, generated, identity, default
    fks: list[list[str]] = field(default_factory=list)          # child, parent, conname, mandatory, one-to-one, child cols, parent cols
    checks: list[list[str]] = field(default_factory=list)       # relname, conname, definition, columns
    indexes: list[list[str]] = field(default_factory=list)      # relname, indexname, unique, definition
    lookup_values: list[list[str]] = field(default_factory=list)  # lookup, code, name_en, name_az, sort_order

    @property
    def lookups(self) -> list[list[str]]:
        return [t for t in self.tables if t[2] == "L"]

    @property
    def entities(self) -> list[list[str]]:
        return [t for t in self.tables if t[2] == "T"]

    def columns_of(self, table: str) -> list[list[str]]:
        return [c for c in self.columns if c[0] == table]

    def checks_of(self, table: str) -> list[list[str]]:
        return [k for k in self.checks if k[0] == table]


def load(settings: Settings, name: str) -> DbCatalog:
    cat = DbCatalog(name=name)
    with db.connect(settings, name) as conn:
        cat.tables = db.query_rows(conn, Q_TABLES)
        cat.columns = db.query_rows(conn, Q_COLUMNS)
        cat.fks = db.query_rows(conn, Q_FKS)
        cat.checks = db.query_rows(conn, Q_CHECKS)
        cat.indexes = db.query_rows(conn, Q_INDEXES)
        lookups = cat.lookups
        if lookups:
            sql = "\nUNION ALL\n".join(
                f"SELECT '{t[0]}', code, name_en, coalesce(name_az, ''), sort_order FROM core.{t[0]}" for t in lookups
            )
            cat.lookup_values = db.query_rows(conn, sql + "\nORDER BY 1, 5, 2")
    return cat
