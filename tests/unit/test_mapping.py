"""Mapping rules engine and mapping validation (no database needed)."""

from generator.mapping import Catalog, build_rows, parse_spec, validate_rows

CATALOG = Catalog(
    columns={
        "cbs_db.account": ["account_id", "account_no", "currency_code", "branch_code", "customer_id", "account_status",
                           "created_at", "updated_at", "row_version"],
        "cbs_db.customer": ["customer_id", "cif_no", "residence_country_code"],
        "los_db.loan_account": ["loan_account_id", "loan_account_no", "settlement_account_no", "cif_no"],
    },
    pk={"cbs_db.account": "account_id", "cbs_db.customer": "customer_id", "los_db.loan_account": "loan_account_id"},
)

SPEC = """
# comment
@account.deposit_account = cbs.account + cbs.customer
account_number = account_no
account_status = account_status | (map)
iban x | not stored here
closing_balance ~ | computed
holder_country ~ customer.residence_country_code | via customer
@loan.lc = OUT_OF_SCOPE | trade finance
@loan.loan_account = los.loan_account
"""


def inv(table, attr, domain="account", pk=False, fk=""):
    return {"mvm_domain": domain, "mvm_table": table, "mvm_attribute": attr,
            "is_primary_key": "True" if pk else "False", "foreign_key_to": fk}


INVENTORY = [
    inv("deposit_account", "deposit_account_id", pk=True),
    inv("deposit_account", "account_number"),
    inv("deposit_account", "account_status"),
    inv("deposit_account", "iban"),
    inv("deposit_account", "closing_balance"),
    inv("deposit_account", "holder_country"),
    inv("deposit_account", "currency_id", fk="reference.currency.currency_id"),
    inv("deposit_account", "home_branch_id", fk="channel.branch.branch_id"),
    inv("deposit_account", "gl_account_id", fk="ledger.gl_account.gl_account_id"),
    inv("deposit_account", "statement_id", fk="account.statement.statement_id"),
    inv("deposit_account", "last_modified_timestamp"),
    inv("deposit_account", "source_system_code"),
    inv("deposit_account", "cif_no"),
    inv("deposit_account", "average_daily_balance"),
    inv("deposit_account", "escheatment_flag"),
    inv("lc", "lc_id", domain="loan", pk=True),
    inv("loan_account", "deposit_account_id", domain="loan", fk="account.deposit_account.deposit_account_id"),
    inv("loan_account", "lc_id", domain="loan", fk="loan.lc.lc_id"),
]


def build():
    errors: list[str] = []
    tables = parse_spec(SPEC, CATALOG, errors)
    rows = build_rows(INVENTORY, tables, CATALOG, errors)
    return {f"{r['mvm_table']}.{r['mvm_attribute']}": r for r in rows}, errors


def test_rules_produce_expected_statuses():
    rows, errors = build()
    assert errors == []
    expect = {
        "deposit_account.deposit_account_id": ("derived", "account_id"),
        "deposit_account.account_number": ("mapped", "account_no"),
        "deposit_account.iban": ("no_source", ""),
        "deposit_account.closing_balance": ("derived", ""),
        "deposit_account.holder_country": ("derived", "residence_country_code"),
        "deposit_account.currency_id": ("derived", "currency_code"),      # business key
        "deposit_account.home_branch_id": ("derived", "branch_code"),    # role-prefixed FK, generic candidate
        "deposit_account.gl_account_id": ("no_source", ""),              # out-of-scope domain
        "deposit_account.statement_id": ("no_source", ""),               # no linking key
        "deposit_account.last_modified_timestamp": ("mapped", "updated_at"),
        "deposit_account.source_system_code": ("derived", ""),
        "deposit_account.cif_no": ("mapped", "cif_no"),                  # same name in a secondary table
        "deposit_account.average_daily_balance": ("derived", ""),        # derived name pattern
        "deposit_account.escheatment_flag": ("no_source", ""),
        "lc.lc_id": ("no_source", ""),                                   # out-of-scope table
        "loan_account.deposit_account_id": ("derived", "settlement_account_no"),
        "loan_account.lc_id": ("no_source", ""),                         # FK to trade finance
    }
    for key, (status, column) in expect.items():
        assert (rows[key]["mapping_status"], rows[key]["source_column"]) == (status, column), key


def test_value_mapping_note_and_join_note():
    rows, _ = build()
    assert rows["deposit_account.account_status"]["transformation"].startswith("value mapping")
    assert rows["deposit_account.cif_no"]["source_table"] == "customer"
    assert "Out of scope: trade finance" == rows["lc.lc_id"]["transformation"]


def test_spec_errors_are_reported():
    errors: list[str] = []
    tables = parse_spec("@account.deposit_account = cbs.account\nnope = no_such_column\ntypo_attr = account_no\n", CATALOG, errors)
    build_rows([inv("deposit_account", "nope")], tables, CATALOG, errors)
    assert any("unknown column cbs_db.account.no_such_column" in e for e in errors)
    assert any("spec attribute not in MVM: account.deposit_account.typo_attr" in e for e in errors)


def test_validation_catches_every_problem_kind():
    inventory = [inv("t", "a"), inv("t", "b"), inv("t", "c")]
    mapping = [
        {"mvm_domain": "account", "mvm_table": "t", "mvm_attribute": "a", "source_db": "cbs_db", "source_table": "x",
         "source_column": "y", "transformation": "direct", "mapping_status": "mapped"},
        {"mvm_domain": "account", "mvm_table": "t", "mvm_attribute": "a", "source_db": "", "source_table": "",
         "source_column": "", "transformation": "", "mapping_status": "mapped"},
        {"mvm_domain": "account", "mvm_table": "t", "mvm_attribute": "zz", "source_db": "", "source_table": "",
         "source_column": "", "transformation": "r", "mapping_status": "weird"},
    ]
    problems = validate_rows(inventory, mapping, {"cbs_db.x.other"})
    text = "\n".join(problems)
    assert "unknown source column cbs_db.x.y" in text
    assert "mapped without source column: account.t.a" in text
    assert "empty transformation: account.t.a" in text
    assert "not an MVM attribute: account.t.zz" in text
    assert "invalid status 'weird'" in text
    assert "present 2 times: account.t.a" in text
    assert "present 0 times: account.t.b" in text


def test_validation_passes_for_consistent_mapping():
    inventory = [inv("t", "a")]
    mapping = [{"mvm_domain": "account", "mvm_table": "t", "mvm_attribute": "a", "source_db": "cbs_db", "source_table": "x",
                "source_column": "y", "transformation": "direct", "mapping_status": "mapped"}]
    assert validate_rows(inventory, mapping, {"cbs_db.x.y"}) == []
