"""DBML rendering details."""

from generator.catalog import DbCatalog
from generator.dbml import render, short_type


def col(table, attnum, name, typ, notnull="N", pk="N", uk="N", fk="", comment="", generated="N", identity="N", default=""):
    return [table, str(attnum), name, typ, notnull, pk, uk, fk, comment, generated, identity, default]


def test_generated_column_is_a_note_not_a_default():
    cat = DbCatalog(name="chn_db")
    cat.tables = [["interaction", "Contacts. Feeds MVM channel.interaction.", "T", "N", "interaction_id", ""]]
    cat.columns = [
        col("interaction", 1, "interaction_id", "bigint", notnull="Y", pk="Y", identity="Y"),
        col("interaction", 2, "status", "character varying(20)", notnull="Y", default="'OPEN'::character varying"),
        col("interaction", 3, "duration_seconds", "integer", generated="Y",
            default="\nCASE\n    WHEN (ended_at IS NULL) THEN NULL::integer\n    ELSE 1\nEND"),
    ]
    text = render(cat)
    assert "  interaction_id bigint [pk, increment]" in text
    assert "  status varchar(20) [not null, default: 'OPEN']" in text
    assert "  duration_seconds integer [note: 'generated (stored): CASE WHEN (ended_at IS NULL) THEN NULL::integer ELSE 1 END']" in text
    assert "default: `" not in text


def test_short_type():
    assert short_type("character varying(30)") == "varchar(30)"
    assert short_type("character(3)") == "char(3)"
    assert short_type("timestamp with time zone") == "timestamptz"
