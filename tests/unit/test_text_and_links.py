"""SQL splitting, marker sections, relative links, link checking, ordering helpers."""

from pathlib import Path

import pytest

from generator.db import split_sql
from generator.links import check_links
from generator.textutil import group_by, md_cell, ps_sort_unique, read_text, rel_link, set_section


def test_split_sql_respects_quotes_comments_and_dollar_quoting():
    sql = """
    -- comment; with semicolon
    CREATE TABLE a (x text DEFAULT 'a;b');  /* block; comment */
    CREATE FUNCTION f() RETURNS void LANGUAGE plpgsql AS $$
    BEGIN PERFORM 1; EXECUTE format($f$SELECT 1; $f$); END $$;
    COMMENT ON TABLE a IS 'it''s; fine';
    -- trailing comment only
    """
    stmts = split_sql(sql)
    assert len(stmts) == 3
    assert stmts[0].endswith("DEFAULT 'a;b')")
    assert "EXECUTE format($f$SELECT 1; $f$)" in stmts[1]
    assert stmts[2].endswith("'it''s; fine'")


def test_split_sql_on_real_conventions_file():
    root = Path(__file__).resolve().parents[2]
    stmts = split_sql(read_text(root / "models" / "physical" / "common" / "00_conventions.sql"))
    # statements keep the comments that precede them (as psql sends them); the procedure body stays in one piece
    proc = [s for s in stmts if "CREATE OR REPLACE PROCEDURE core.apply_standard_columns" in s]
    assert len(proc) == 1 and proc[0].rstrip().endswith("END $$")
    assert all(not s.rstrip().endswith(";") for s in stmts)
    assert sum("CREATE OR REPLACE" in s for s in stmts) == 7


def test_set_section_replaces_and_appends(tmp_path):
    f = tmp_path / "doc.md"
    f.write_text("# T\r\n\r\n<!-- BEGIN X -->\r\nold\r\n<!-- END X -->\r\ntail\r\n", encoding="utf-8")
    set_section(f, "X", "new content\n\n")
    text = f.read_bytes().decode("utf-8")
    assert "<!-- BEGIN X -->\nnew content\n<!-- END X -->" in text
    assert "\r" not in text and not text.startswith("﻿")
    set_section(f, "Y", "added", append_if_missing=True)
    assert f.read_text(encoding="utf-8").endswith("<!-- BEGIN Y -->\nadded\n<!-- END Y -->\n")
    with pytest.raises(ValueError):
        set_section(f, "MISSING", "x")


def test_rel_link_files_and_folders(tmp_path):
    doc = tmp_path / "models" / "physical" / "cbs_db" / "erd.md"
    assert rel_link(doc, tmp_path / "models" / "physical" / "cbs_db", is_dir=True) == "./"
    assert rel_link(doc, tmp_path / "dictionary" / "cbs_db.md") == "../../../dictionary/cbs_db.md"
    assert rel_link(tmp_path / "README.md", tmp_path / "models" / "physical" / "cbs_db", is_dir=True) == "models/physical/cbs_db/"


def test_check_links_reports_missing_and_empty_targets(tmp_path):
    (tmp_path / "sub").mkdir()
    (tmp_path / "sub" / "b.md").write_text("ok", encoding="utf-8")
    a = tmp_path / "a.md"
    a.write_text("[ok](sub/b.md) [dir](sub/) [web](https://x.y) [anchor](#top) [bad](nope.md) [empty]()", encoding="utf-8")
    report = check_links([a], root=tmp_path)
    assert report.checked == 4
    assert sorted(t for _, t in report.broken) == ["", "nope.md"]


def test_check_links_ignores_code(tmp_path):
    a = tmp_path / "a.md"
    a.write_text("Fixed `[DDL]()` to `[DDL](./)`.\n\n```\n[x](missing.md)\n```\n[real](missing.md)\n", encoding="utf-8")
    report = check_links([a], root=tmp_path)
    assert report.checked == 1
    assert [t for _, t in report.broken] == ["missing.md"]


def test_md_cell_escapes_pipes_and_newlines():
    assert md_cell("a|b\r\nc") == "a\\|b c"
    assert md_cell(None) == ""


def test_ps_sort_unique_windows_order():
    values = ["b.x (mapped)", "a_b (derived)", "a.b (mapped)", "A.B (mapped)", "a1 (mapped)"]
    # punctuation before digits before letters; '.' before '_'; case-insensitive uniqueness (first spelling kept)
    assert ps_sort_unique(values) == ["a.b (mapped)", "a_b (derived)", "a1 (mapped)", "b.x (mapped)"]


def test_group_by_keeps_first_appearance_order():
    groups = group_by(["b1", "a1", "B2", "a2"], key=lambda s: s[0])
    assert [(k, len(v)) for k, v in groups] == [("b", 2), ("a", 2)]
