"""Coverage statistics, no_source reasons, logical types and checks on the committed project files."""

from pathlib import Path

from generator.docs import logical_type, no_source_reason, render_coverage, status_counts
from generator.links import check_links
from generator.mapping import INVENTORY_FILE, MAPPING_FILE, validate_rows
from generator.textutil import read_csv

ROOT = Path(__file__).resolve().parents[2]


def row(status, transformation="x", domain="account", table="t"):
    return {"mvm_domain": domain, "mvm_table": table, "mvm_attribute": "a", "source_db": "", "source_table": "",
            "source_column": "", "transformation": transformation, "mapping_status": status}


def test_status_counts_and_percentages():
    rows = [row("mapped")] * 2 + [row("derived")] + [row("no_source", "No counterpart captured in the OLTP sources")]
    assert status_counts(rows) == {"mapped": 2, "derived": 1, "no_source": 1}
    text = render_coverage(rows)
    assert "| mapped | 2 | 50.0 % |" in text
    assert "| **total** | **4** | 100 % | |" in text
    assert "| Not captured in the OLTP sources | 1 |" in text


def test_no_source_reason_categories():
    assert no_source_reason(row("no_source", "FK to out-of-scope MVM domain 'ledger' (ledger.x)")) == "FK to an out-of-scope MVM domain"
    assert no_source_reason(row("no_source", "Out of scope: trade finance")) == "Out-of-scope trade-finance table"
    assert no_source_reason(row("no_source", "No linking key to a.b in the source")) == "No linking key in the sources"
    assert no_source_reason(row("no_source", "US ACH SEC code not applicable")) == "Jurisdiction-specific (US) or not allowed (PCI)"
    assert no_source_reason(row("no_source", "No counterpart captured in the OLTP sources")) == "Not captured in the OLTP sources"
    assert no_source_reason(row("mapped")) is None


def test_logical_types():
    assert logical_type("bigint", "account_id", False) == "Identifier"
    assert logical_type("numeric(19,4)", "amount", False) == "Amount"
    assert logical_type("numeric(9,6)", "latitude", False) == "Coordinate"
    assert logical_type("character(3)", "currency_code", False) == "CurrencyCode"
    assert logical_type("character(7)", "fin", False) == "Identifier"
    assert logical_type("character varying(30)", "account_status", False) == "Code"
    assert logical_type("character varying(300)", "display_name", False) == "Text"


def test_committed_mapping_is_complete_and_consistent():
    """The committed CSV covers every MVM attribute exactly once (no database needed)."""
    inventory = read_csv(INVENTORY_FILE)
    mapping = read_csv(MAPPING_FILE)
    assert len(inventory) == 3535
    referenced = {f"{m['source_db']}.{m['source_table']}.{m['source_column']}" for m in mapping if m["source_column"]}
    assert validate_rows(inventory, mapping, referenced) == []


def test_committed_documents_have_no_broken_links():
    report = check_links(root=ROOT)
    assert report.checked > 500
    assert report.broken == [], report.broken[:10]
