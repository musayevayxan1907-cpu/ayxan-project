"""MVM -> OLTP mapping: build mapping/mvm_to_oltp_mapping.csv from the curated spec and validate it.

Port of scripts/build-mapping.ps1 and tests/validate_mapping.ps1. Rules for attributes without an explicit
spec line (in this order): primary key -> derived surrogate; FK -> out-of-scope domain / trade finance =
no_source, otherwise resolved by business key (derived) or no_source when no linking key exists; audit
synonyms -> mapped; source-system constants -> derived; same-name column in the primary / secondary source
tables -> mapped; score / band / aggregate names -> derived; anything else -> no_source.
The build fails if the spec references an unknown table / column or an attribute that is not in the MVM.
"""

from __future__ import annotations

import re
from collections.abc import Sequence
from dataclasses import dataclass, field
from pathlib import Path

from . import db
from .config import MAPPING_ROOT, SOURCE_DATABASES, SOURCE_ROOT, Settings
from .textutil import read_csv, read_text, write_csv, write_text

SPEC_FILE = MAPPING_ROOT / "mvm_to_oltp_mapping.spec"
INVENTORY_FILE = SOURCE_ROOT / "mvm_attributes.csv"
MAPPING_FILE = MAPPING_ROOT / "mvm_to_oltp_mapping.csv"
FIELDS = ["mvm_domain", "mvm_table", "mvm_attribute", "source_db", "source_table", "source_column", "transformation", "mapping_status"]
STATUSES = ("mapped", "derived", "no_source")

DB_ALIAS = {"mdm": "mdm_db", "crm": "crm_db", "cbs": "cbs_db", "pay": "pay_db", "los": "los_db", "chn": "chn_db"}
IN_SCOPE = ("customer", "account", "payment", "loan", "channel", "reference")

# FK business-key candidates per MVM target table ('*x' = first column ending with x)
BUSINESS_KEYS: dict[str, list[str]] = {
    "customer.party": ["customer_id", "cif_no", "*cif_no"], "customer.individual_profile": ["customer_id"],
    "customer.corporate_profile": ["customer_id"], "customer.kyc_record": ["kyc_record_id", "kyc_ref"],
    "customer.onboarding_case": ["onboarding_case_id", "onboarding_case_no", "case_no"],
    "customer.risk_rating": ["customer_risk_rating_id"], "customer.segment": ["segment_id"],
    "customer.account_holder": ["account_holder_id"], "customer.party_address": ["customer_address_id"],
    "customer.party_contact": ["customer_contact_id"], "customer.party_document": ["party_document_id"],
    "customer.party_identifier": ["customer_id_document_id"], "customer.party_relationship": ["customer_relationship_id"],
    "account.deposit_account": ["account_id", "account_no", "settlement_account_no", "*account_no"],
    "account.holder": ["account_holder_id"], "account.statement": ["statement_id"],
    "account.interest_rate": ["product_interest_rate_id"], "account.standing_order": ["standing_order_id", "standing_order_no"],
    "account.account_transaction": ["account_transaction_id", "transaction_ref"], "account.hold": ["account_hold_id", "hold_ref"],
    "account.overdraft_facility": ["overdraft_facility_id"], "account.direct_debit_mandate": ["direct_debit_mandate_id", "mandate_ref"],
    "channel.channel": ["channel_id", "channel_code", "*channel_code"], "channel.branch": ["branch_id", "branch_code", "*branch_code"],
    "channel.atm": ["atm_id", "atm_code"], "channel.digital_channel": ["digital_application_id"],
    "channel.session": ["digital_session_id", "session_ref"], "channel.interaction": ["interaction_id"],
    "channel.atm_transaction": ["atm_transaction_id", "atm_transaction_ref"],
    "loan.facility": ["facility_id", "facility_no", "los_facility_no"], "loan.credit_application": ["credit_application_id", "application_no"],
    "loan.loan_account": ["loan_account_id", "loan_account_no"], "loan.amortization_schedule": ["repayment_schedule_id"],
    "loan.drawdown": ["disbursement_id"], "loan.disbursement": ["disbursement_id"], "loan.repayment": ["repayment_id"],
    "loan.credit_review": ["credit_review_id"], "loan.loan_ecl_provision": ["loan_provision_id"], "loan.modification": ["loan_modification_id"],
    "loan.guarantee": ["guarantee_id"], "loan.collateral_link": ["loan_collateral_link_id"], "loan.covenant": ["covenant_id"],
    "loan.pricing": ["loan_rate_history_id"], "loan.write_off": ["write_off_id"],
    "payment.instruction": ["payment_order_id", "payment_order_ref"], "payment.payment_transaction": ["payment_order_id", "payment_order_ref"],
    "payment.beneficiary": ["beneficiary_id"], "payment.card": ["card_id", "card_token"], "payment.merchant": ["merchant_id", "merchant_code"],
    "payment.correspondent_bank": ["correspondent_account_id"], "payment.payment_channel": ["payment_rail_id", "*payment_rail_id"],
    "payment.routing": ["routing_rule_id"], "payment.fx_transaction": ["fx_conversion_id", "deal_ref"],
    "payment.payment_mandate": ["direct_debit_mandate_id", "mandate_ref"], "payment.reconciliation": ["reconciliation_run_id"],
    "payment.status_event": ["payment_status_event_id"], "payment.return": ["payment_return_id"],
    "payment.clearing_record": ["clearing_record_id"], "payment.sanction_screening": ["sanction_screening_result_id"],
    "payment.card_transaction": ["card_transaction_id", "card_transaction_ref"],
    "reference.currency": ["currency_code", "*currency_code"], "reference.country": ["country_code", "*country_code", "iso_alpha3"],
    "reference.jurisdiction": ["country_code", "*country_code", "iso_alpha3"],
    "reference.bic_directory": ["swift_bic", "*swift_bic", "bank_code", "*bank_code", "*_bic"],
    "reference.lei_registry": ["lei_code"], "reference.holiday_calendar": ["holiday_calendar_id", "calendar_code"],
    "reference.rate_benchmark": ["rate_benchmark_id", "benchmark_code"], "reference.benchmark_rate_fixing": ["benchmark_rate_fixing_id"],
    "reference.exchange_rate": ["exchange_rate_id", "*currency_code"], "reference.product_type": ["product_type_code", "*product_type_code"],
    "reference.industry_code": ["industry_code_id", "industry_code"],
}

AUDIT_SYNONYMS = {
    "created_timestamp": "created_at", "record_created_timestamp": "created_at", "created_by": "created_by",
    "updated_timestamp": "updated_at", "last_modified_timestamp": "updated_at", "modified_timestamp": "updated_at",
    "last_updated_timestamp": "updated_at", "record_updated_timestamp": "updated_at", "last_modified_by": "updated_by",
    "version_number": "row_version",
}
CONSTANT_SYSTEM = {"source_system", "source_system_code", "system_source", "data_source_system", "generated_by_system",
                   "calendar_source_system", "relationship_source_system"}
DERIVED_PATTERN = re.compile(r"(_score$|_band$|^average_|_average_|_count$|_ratio$|percentage$|_pct$|utilization|data_quality|cumulative|^total_|_cohort$|^days_in_period$)", re.I)

_HEADER = re.compile(r"^@(\w+\.\w+)\s*=\s*(.+)$", re.I)
_OOS = re.compile(r"^OUT_OF_SCOPE\s*\|\s*(.+)$", re.I)
_LINE = re.compile(r"^([\w.]+)\s*(=|~|x)\s*(.*)$", re.I)
_NOTE = re.compile(r"^(.*?)\s*\|\s*(.*)$", re.I)
_MAP = re.compile(r"\(map\)", re.I)


# ============================================================================= catalogue
@dataclass
class Catalog:
    columns: dict[str, list[str]] = field(default_factory=dict)  # "db.table" -> columns in order
    pk: dict[str, str] = field(default_factory=dict)              # "db.table" -> first PK column

    def has(self, table: str, column: str) -> bool:
        return column in self.columns.get(table, [])


CATALOG_SQL = """
SELECT c.relname, a.attname,
       CASE WHEN EXISTS (SELECT 1 FROM pg_constraint p WHERE p.conrelid = c.oid AND p.contype = 'p' AND p.conkey[1] = a.attnum) THEN 'Y' ELSE 'N' END
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE n.nspname = 'core' AND c.relkind IN ('r','p') AND NOT c.relispartition AND c.relname NOT LIKE 'lkp\\_%'
ORDER BY c.relname, a.attnum
"""


def load_catalog(settings: Settings) -> Catalog:
    cat = Catalog()
    for name in SOURCE_DATABASES:
        with db.connect(settings, name) as conn:
            for table, column, is_pk in db.query_rows(conn, CATALOG_SQL):
                key = f"{name}.{table}"
                cat.columns.setdefault(key, []).append(column)
                if is_pk == "Y":
                    cat.pk[key] = column
    return cat


# ============================================================================= spec
@dataclass
class SpecTable:
    name: str
    oos: str | None = None
    src: list[str] = field(default_factory=list)  # "db.table", primary first
    explicit: dict[str, dict] = field(default_factory=dict)


def _expand_table(t: str) -> str:
    alias, table = t.split(".")
    return f"{DB_ALIAS.get(alias, alias)}.{table}"


def parse_spec(text: str, catalog: Catalog, errors: list[str]) -> dict[str, SpecTable]:
    tables: dict[str, SpecTable] = {}
    cur: SpecTable | None = None
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        m = _HEADER.match(line)
        if m:
            name, rhs = m.group(1), m.group(2)
            cur = SpecTable(name=name)
            oos = _OOS.match(rhs)
            if oos:
                cur.oos = oos.group(1)
            else:
                cur.src = [_expand_table(s.strip()) for s in rhs.split("+")]
            for s in cur.src:
                if s not in catalog.columns:
                    errors.append(f"unknown source table {s} in @{name}")
            tables[name] = cur
            continue
        m = _LINE.match(line)
        if m:
            attr, op, rest = m.group(1), m.group(2).lower(), m.group(3)
            if "." in attr:
                parts = attr.split(".")
                cur = tables.get(f"{parts[0]}.{parts[1]}")
                attr = parts[2]
                if cur is None:
                    errors.append(f"qualified line for unknown table: {line}")
                    continue
            ref, note = rest, ""
            nm = _NOTE.match(rest)
            if nm:
                ref, note = nm.group(1), nm.group(2)
            if cur is None:
                errors.append(f"line before any @table header: {line}")
                continue
            cur.explicit[attr] = {"op": op, "ref": ref.strip(), "note": note.strip()}
            continue
        errors.append(f"unparsed line: {line}")
    return tables


def _resolve_ref(t: SpecTable, ref: str, ctx: str, catalog: Catalog, errors: list[str]) -> dict | None:
    if not ref:
        return None
    p = ref.split(".")
    if len(p) == 3:
        tbl, col = f"{DB_ALIAS.get(p[0], p[0])}.{p[1]}", p[2]
    elif len(p) == 2:
        tbl = next((s for s in t.src if s.split(".")[1] == p[0]), None)
        if tbl is None:
            tbl = f"{t.src[0].split('.')[0]}.{p[0]}"
        col = p[1]
    else:
        tbl, col = t.src[0], p[0]
    if not catalog.has(tbl, col):
        errors.append(f"{ctx} -> unknown column {tbl}.{col}")
    db_name, table = tbl.split(".", 1)
    return {"db": db_name, "table": table, "column": col}


def _find_col(t: SpecTable, names: Sequence[str], catalog: Catalog) -> tuple[str, str] | None:
    """Primary table first, then secondary tables; within a table the names in priority order."""
    for s in t.src:
        cols = catalog.columns.get(s, [])
        for n in names:
            if n.startswith("*"):
                hit = next((c for c in cols if c.endswith(n[1:])), None)
                if hit:
                    return s, hit
            elif n in cols:
                return s, n
    return None


# ============================================================================= build
def build_rows(inventory: list[dict], tables: dict[str, SpecTable], catalog: Catalog,
               errors: list[str], review: list[str] | None = None) -> list[dict]:
    review = review if review is not None else []
    rows: list[dict] = []
    for a in inventory:
        tname = f"{a['mvm_domain']}.{a['mvm_table']}"
        attr = a["mvm_attribute"]
        t = tables.get(tname)
        if t is None:
            errors.append(f"no spec for table {tname}")
            continue
        r = {"mvm_domain": a["mvm_domain"], "mvm_table": a["mvm_table"], "mvm_attribute": attr,
             "source_db": "", "source_table": "", "source_column": "", "transformation": "", "mapping_status": ""}

        def put(status: str, ref: dict | None, note: str) -> None:
            r["mapping_status"] = status
            if ref:
                r["source_db"], r["source_table"], r["source_column"] = ref["db"], ref["table"], ref["column"]
            r["transformation"] = note

        def src_ref(tbl: str, col: str) -> dict:
            d, tb = tbl.split(".", 1)
            return {"db": d, "table": tb, "column": col}

        if t.oos:
            put("no_source", None, f"Out of scope: {t.oos}")
        elif attr in t.explicit:
            e = t.explicit[attr]
            note = _MAP.sub("value mapping (source code list -> MVM valid values)", e["note"])
            if e["op"] == "=":
                ref = _resolve_ref(t, e["ref"], f"{tname}.{attr}", catalog, errors)
                prim = t.src[0].split(".")[1]
                if not note:
                    note = "direct" if ref["table"] == prim else f"direct, joined from {ref['db']}.{ref['table']}"
                elif ref["table"] != prim:
                    note = f"joined from {ref['db']}.{ref['table']}; {note}"
                put("mapped", ref, note)
            elif e["op"] == "~":
                ref = _resolve_ref(t, e["ref"], f"{tname}.{attr}", catalog, errors) if e["ref"] else None
                put("derived", ref, note)
            else:
                put("no_source", None, note or "No counterpart captured in the OLTP sources")
        elif a["is_primary_key"].lower() == "true":
            pk_col = catalog.pk.get(t.src[0], "")
            d, tb = t.src[0].split(".", 1)
            put("derived", {"db": d, "table": tb, "column": pk_col}, f"Surrogate key generated in the lakehouse from {d}.{tb}.{pk_col}")
        elif a["foreign_key_to"] or attr == "aml_alert_id":
            target = a["foreign_key_to"] or "compliance.aml_alert.aml_alert_id"
            tp = target.split(".")
            t_table = f"{tp[0]}.{tp[1]}"
            if tp[0] not in IN_SCOPE:
                put("no_source", None, f"FK to out-of-scope MVM domain '{tp[0]}' ({t_table})")
            elif t_table in tables and tables[t_table].oos:
                put("no_source", None, f"FK to out-of-scope trade-finance table {t_table}")
            else:
                names = [attr]
                base = f"{tp[1]}_id"
                cands = BUSINESS_KEYS.get(t_table, [])
                if attr.endswith(f"_{base}") and attr != base:
                    role = attr[: len(attr) - len(base)]
                    names += [role + c for c in cands if not c.startswith("*")]
                names += cands
                if t_table == tname:
                    hit = _find_col(t, [attr], catalog)
                    if hit:
                        put("derived", src_ref(*hit), f"Self-reference resolved in the lakehouse via {hit[1]}")
                    else:
                        put("derived", None, "Self-reference resolved in the lakehouse (no explicit source link)")
                else:
                    hit = _find_col(t, names, catalog)
                    if hit:
                        put("derived", src_ref(*hit), f"Resolve {t_table} surrogate key by {hit[1]}")
                    else:
                        put("no_source", None, f"No linking key to {t_table} in the source")
                        review.append(f"FK-NOLINK {tname}.{attr} -> {t_table}")
        elif attr in AUDIT_SYNONYMS:
            put("mapped", src_ref(t.src[0], AUDIT_SYNONYMS[attr]), "Standard audit column")
        elif attr in CONSTANT_SYSTEM:
            put("derived", None, f"Constant source-system code assigned at ingestion ({t.src[0].split('.')[0]})")
        else:
            hit = _find_col(t, [attr], catalog)
            if hit:
                put("mapped", src_ref(*hit), "direct")
            elif DERIVED_PATTERN.search(attr):
                put("derived", None, "Computed in the lakehouse (aggregate / score / band)")
                review.append(f"DERIVED-PATTERN {tname}.{attr}")
            else:
                put("no_source", None, "No counterpart captured in the OLTP sources")
                review.append(f"NO-SOURCE-DEFAULT {tname}.{attr}")
        rows.append(r)

    # explicit lines that name no MVM attribute (typos)
    attrs_by_table: dict[str, set[str]] = {}
    for a in inventory:
        attrs_by_table.setdefault(f"{a['mvm_domain']}.{a['mvm_table']}", set()).add(a["mvm_attribute"])
    for t in tables.values():
        for k in t.explicit:
            if k not in attrs_by_table.get(t.name, set()):
                errors.append(f"spec attribute not in MVM: {t.name}.{k}")
    return rows


def build_mapping(settings: Settings, spec: Path = SPEC_FILE, inventory_file: Path = INVENTORY_FILE,
                  out_csv: Path = MAPPING_FILE, review_out: Path | None = None, log=print) -> list[str]:
    """Build the mapping CSV. Returns the list of errors (empty = success)."""
    catalog = load_catalog(settings)
    errors: list[str] = []
    tables = parse_spec(read_text(spec), catalog, errors)
    review: list[str] = []
    rows = build_rows(read_csv(inventory_file), tables, catalog, errors, review)
    write_csv(out_csv, FIELDS, rows)
    if review_out:
        write_text(review_out, "\n".join(review) + "\n")
    log(f"rows: {len(rows)}")
    for status in STATUSES:
        log(f"{status}: {sum(1 for r in rows if r['mapping_status'] == status)}")
    log(f"errors: {len(errors)}")
    for e in errors[:60]:
        log(f"  {e}")
    return errors


# ============================================================================= validate
def validate_rows(inventory: list[dict], mapping: list[dict], catalog_columns: set[str]) -> list[str]:
    """Independent checks: every MVM attribute exactly once, valid statuses, coherent source columns."""
    problems: list[str] = []
    expected: dict[str, int] = {f"{a['mvm_domain']}.{a['mvm_table']}.{a['mvm_attribute']}": 0 for a in inventory}
    for m in mapping:
        k = f"{m['mvm_domain']}.{m['mvm_table']}.{m['mvm_attribute']}"
        if k not in expected:
            problems.append(f"not an MVM attribute: {k}")
        else:
            expected[k] += 1
        status = m["mapping_status"]
        if status not in STATUSES:
            problems.append(f"invalid status '{status}' for {k}")
        if status == "mapped" and not m["source_column"]:
            problems.append(f"mapped without source column: {k}")
        if status == "no_source" and m["source_column"]:
            problems.append(f"no_source with a source column: {k}")
        if not m["transformation"]:
            problems.append(f"empty transformation: {k}")
        if m["source_column"]:
            col = f"{m['source_db']}.{m['source_table']}.{m['source_column']}"
            if col not in catalog_columns:
                problems.append(f"unknown source column {col} (for {m['mvm_table']}.{m['mvm_attribute']})")
    for k, n in expected.items():
        if n != 1:
            problems.append(f"MVM attribute present {n} times: {k}")
    return problems


ALL_COLUMNS_SQL = """
SELECT c.relname, a.attname FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'core' AND c.relkind IN ('r','p') AND NOT c.relispartition AND a.attnum > 0 AND NOT a.attisdropped
"""


def validate_mapping(settings: Settings, log=print) -> list[str]:
    columns: set[str] = set()
    for name in SOURCE_DATABASES:
        with db.connect(settings, name) as conn:
            columns.update(f"{name}.{t}.{c}" for t, c in db.query_rows(conn, ALL_COLUMNS_SQL))
    inventory = read_csv(INVENTORY_FILE)
    mapping = read_csv(MAPPING_FILE)
    problems = validate_rows(inventory, mapping, columns)
    log(f"mapping rows: {len(mapping)}; MVM attributes: {len(inventory)}; problems: {len(problems)}")
    for p in problems[:50]:
        log(f"  {p}")
    log("mapping validation PASSED" if not problems else "mapping validation FAILED")
    return problems
