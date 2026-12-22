# Physical model — PostgreSQL 18

[← README](../../README.md) · [Source systems](../../source/source_systems.md) · [Conceptual model](../conceptual/conceptual_model.md) · Logical models: [mdm](../logical/mdm.md) · [crm](../logical/crm.md) · [cbs](../logical/cbs.md) · [pay](../logical/pay.md) · [los](../logical/los.md) · [chn](../logical/chn.md) · [Dictionary](../../dictionary/) · [AZ glossary](../../dictionary/glossary-az.md)

The physical model consists of one folder per database under [`models/physical/`](./). Each folder holds three things:
- **PostgreSQL DDL** — the files `00_…` to `05_…`;
- a **DBML** file — `<db>.dbml`, for dbdiagram.io or any other DBML tool;
- a **physical ERD** — `erd.md`, a Mermaid diagram with PostgreSQL types.

The DBML file and the ERD are generated from the deployed catalogue by `python -m generator docs`.

This document describes the conventions that every database follows. Table- and column-level details are in each table's `COMMENT ON TABLE` / `COMMENT ON COLUMN` and in the generated [data dictionary](../../dictionary/).

| Database | DDL | DBML | Physical ERD | Dictionary |
|---|---|---|---|---|
| `mdm_db` | [mdm_db/](mdm_db/) | [mdm_db.dbml](mdm_db/mdm_db.dbml) | [erd.md](mdm_db/erd.md) | [mdm_db.md](../../dictionary/mdm_db.md) |
| `crm_db` | [crm_db/](crm_db/) | [crm_db.dbml](crm_db/crm_db.dbml) | [erd.md](crm_db/erd.md) | [crm_db.md](../../dictionary/crm_db.md) |
| `cbs_db` | [cbs_db/](cbs_db/) | [cbs_db.dbml](cbs_db/cbs_db.dbml) | [erd.md](cbs_db/erd.md) | [cbs_db.md](../../dictionary/cbs_db.md) |
| `pay_db` | [pay_db/](pay_db/) | [pay_db.dbml](pay_db/pay_db.dbml) | [erd.md](pay_db/erd.md) | [pay_db.md](../../dictionary/pay_db.md) |
| `los_db` | [los_db/](los_db/) | [los_db.dbml](los_db/los_db.dbml) | [erd.md](los_db/erd.md) | [los_db.md](../../dictionary/los_db.md) |
| `chn_db` | [chn_db/](chn_db/) | [chn_db.dbml](chn_db/chn_db.dbml) | [erd.md](chn_db/erd.md) | [chn_db.md](../../dictionary/chn_db.md) |

## 1. Platform and layout
| Item | Choice |
|---|---|
| DBMS | PostgreSQL **18** (latest stable major; validated on 18.7) |
| Databases | `mdm_db`, `crm_db`, `cbs_db`, `pay_db`, `los_db`, `chn_db` — one per source system |
| Schema | `core` in every database (operational tables, lookups, conventions) |
| Encoding | UTF8 (Azerbaijani letters ə ş ç ğ ı ö ü); `TEMPLATE template0` |
| Time | All timestamps are `timestamptz`. Server `timezone = UTC`; the business time zone is Asia/Baku (UTC+4) |
| Size | 105 business tables + 47 code lists = 152 tables |

## 2. Files and deployment order
```
models/physical/common/00_conventions.sql   shared procedures & trigger functions (run in every DB)
models/physical/<db>/00_create_database.sql run in the maintenance DB (postgres)
                     01_lookups.sql         code-list tables + their values
                     02_tables.sql          business tables, PK / FK / UNIQUE / CHECK, comments, partitions
                     03_standard_columns_triggers.sql  audit + soft-delete columns & triggers, status-history triggers
                     04_indexes.sql         business-key (partial unique) and access-path indexes, FK indexes
                     05_cdc_publication.sql logical-replication publication
                     <db>.dbml, erd.md      generated (python -m generator docs)
```
Databases are deployed in the order `mdm_db`, `crm_db`, `cbs_db`, `pay_db`, `los_db`, `chn_db`. `python -m generator deploy` runs everything in this order and stops at the first error. It sends the statements one by one in autocommit mode, as psql does, so `psql` itself is not needed. Connection settings come from `.env` (see `.env.example`). Use `--recreate` to drop and recreate (dev only) and `--only cbs_db,pay_db` to deploy a subset. The order matters: partial unique indexes reference `is_deleted`, which step 03 adds.

## 3. Naming
| Object | Convention | Example |
|---|---|---|
| Tables, columns | `snake_case`, singular nouns | `account_holder` |
| Primary key | `<table>_id`, constraint `pk_<table>` | `account_id`, `pk_account` |
| Foreign key | `fk_<table>__<target>` | `fk_account__customer` |
| Unique | `uq_<table>_<what>` | `uq_account_iban` |
| Check | `ck_<table>_<what>` | `ck_account_iban` |
| Index | `ix_<table>_<what>`; auto-generated FK indexes `ix_<table>__<cols>` | `ix_account_status` |
| Code list | `lkp_<name>` with `code` PK | `lkp_account_status` |
| Status history | `<entity>_status_history` | `account_status_history` |
| Triggers | `trg_<table>_audit`, `trg_<table>_no_delete`, `trg_<entity>_status_history` | |
| Cross-system key columns | named after the target business key | `cif_no`, `branch_code`, `payment_order_ref` |
| Codes and flags | `*_code`, `*_type`, `*_status`; booleans as `is_*` / `has_*` / `*_enabled` | |

## 4. Data types
| Logical type | PostgreSQL type | Notes |
|---|---|---|
| Identifier (surrogate) | `bigint GENERATED ALWAYS AS IDENTITY` | never exposed outside the system |
| Identifier (business) | `varchar(n)` / `char(n)` + CHECK | see §5 |
| Code | `varchar(30)` → FK to `lkp_*`, or CHECK for small technical lists | |
| Amount | `numeric(19,4)` | always with a `currency_code` column |
| Rate (% p.a.) | `numeric(9,6)` | 9.500000 = 9.5 % |
| FX rate | `numeric(19,8)` | AZN per `nominal` units |
| Percent | `numeric(5,2)` | 0–100 |
| Currency / country | `char(3)` | ISO 4217 / ISO 3166 alpha-3 |
| Date / Timestamp | `date` / `timestamptz` | |
| Flag | `boolean NOT NULL DEFAULT …` | |
| IP address | `inet` | |

Domains and enum types are deliberately **not** used. Plain base types with CHECK constraints and lookup tables are understood by every CDC connector and lakehouse reader, and lookup tables can be extended without DDL.

## 5. Azerbaijani business-identifier rules (CHECK constraints)
| Identifier | Rule |
|---|---|
| CIF number | `^[0-9]{10}$` |
| FİN (personal identification number) | `^[0-9A-Z]{7}$` |
| VÖEN (taxpayer number) | `^[0-9]{10}$` |
| AZ IBAN | `^AZ[0-9]{2}[A-Z]{4}[A-Z0-9]{20}$` (28 chars); in `cbs_db.account` the last 20 chars = `account_no` |
| Any IBAN (counterparties) | `^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$` |
| SWIFT BIC | `^[A-Z]{4}[A-Z]{2}[A-Z0-9]{2}([A-Z0-9]{3})?$` |
| CBAR bank code | `^[0-9]{6}$` |
| Phone | E.164 `^\+[1-9][0-9]{6,14}$`; IPS mobile alias `^\+994[0-9]{9}$` |
| AZ postal code | `^AZ[0-9]{4}$` |
| Tax id on payments | `^([0-9]{10}\|[0-9A-Z]{7})$` (VÖEN or FİN) |
| LEI | `^[A-Z0-9]{18}[0-9]{2}$` |
| Masked PAN | `^[0-9]{6}[*]{2,9}[0-9]{4}$` |

## 6. Standard columns (every table)
Added by `core.apply_standard_columns()` and maintained by `core.fn_set_audit_columns()`:

| Column | Type | Behaviour |
|---|---|---|
| `created_at` | timestamptz | set on insert (an explicit value is kept, e.g. for migrations) |
| `created_by` | varchar(100) | `app.username` session setting, else `session_user`; immutable after insert |
| `updated_at` | timestamptz | set to `now()` on every update — usable as a CDC / incremental watermark |
| `updated_by` | varchar(100) | from `app.username` unless explicitly set in the UPDATE |
| `row_version` | integer | 1 on insert, +1 on every update — optimistic locking (`WHERE row_version = :v`) |
| `is_deleted` | boolean | soft-delete flag |
| `deleted_at`, `deleted_by` | | filled when `is_deleted` becomes true; cleared on undelete |

Applications set the acting user per transaction:
```sql
BEGIN;
SET LOCAL app.username      = 'teller.0042';
SET LOCAL app.change_reason = 'court order 2-1234/2026';   -- optional, goes to status history
UPDATE core.account SET account_status = 'FROZEN' WHERE account_no = '...';
COMMIT;
```

## 7. Soft delete
- **Physical `DELETE` is blocked** on every table by `trg_<table>_no_delete`, which raises `P0001`. To delete a row, set `is_deleted = true`.
- Business-key uniqueness is enforced **among non-deleted rows** with partial unique indexes (`... WHERE NOT is_deleted`).
- DBA escape hatch, for data-retention purges only: `SET LOCAL app.allow_hard_delete = 'on'`.
- Append-only ledgers (`account_transaction`, `card_transaction`, `atm_transaction`, `login_event`) are never soft-deleted. Corrections are reversal rows.

## 8. History
| Mechanism | Tables |
|---|---|
| **Status-history tables**, filled by `core.fn_capture_status_history()` (AFTER INSERT / UPDATE OF status) | `customer_status_history`, `account_status_history` (cbs); `onboarding_case_status_history`, `kyc_status_history` (crm); `payment_status_event`, `card_status_history` (pay); `credit_application_status_history`, `loan_status_history` (los) |
| **Effective-dated rows** (`valid_from` / `valid_to`, `effective_from` / `effective_to`) | addresses, contacts, relationships, holders, limits, rate grids, fee schedule, exchange rates, risk ratings, segment and RM assignments, loan rate history |
| **Versioned rows** | `kyc_record.is_current`, `repayment_schedule.schedule_version`, `customer_risk_rating` |
| **Append-only events / snapshots** | postings, card and ATM transactions, logins, sessions, interactions, `account_balance`, `delinquency_snapshot`, `loan_provision` |
| **Everything else** | full change history is available downstream through CDC (`row_version`, `updated_at`) |

Each history row stores the old and new status, `changed_at`, `changed_by`, and `change_reason`. The reason comes from the row's `status_reason` column or the `app.change_reason` setting.

## 9. Partitioning
| Table | Partition key | Granularity |
|---|---|---|
| `cbs_db.core.account_transaction` | `booking_date` | monthly |
| `pay_db.core.card_transaction` | `transaction_at` | monthly |
| `chn_db.core.atm_transaction` | `transaction_at` | monthly |
| `chn_db.core.login_event` | `event_at` | monthly |

- **Pre-created range:** partitions exist for **2026-01 … 2027-12**, plus a `_pdefault` partition.
- **Yearly maintenance:** create the next year's partitions **before** they are needed. Rows that land in the default partition block the later creation of the matching monthly partition.
  ```sql
  CALL core.ensure_monthly_partitions('core.account_transaction', DATE '2028-01-01', 12);
  ```
- **Keys on partitioned tables:** primary and unique keys include the partition key, e.g. `(account_transaction_id, booking_date)`. Other tables therefore reference these ledgers by business key (`transaction_ref`), not by FK.
- `payment_order` is **not** partitioned, so that messages, clearing records, returns and status events can reference it with FKs.

## 10. Indexing
- **FK indexes:** every foreign key has a supporting index. `core.create_missing_fk_indexes()` creates any that are missing, and the structure test verifies this.
- **Business keys:** unique business keys use partial unique indexes on non-deleted rows.
- **Cross-system keys:** `cif_no`, `account_no`, `iban`, `card_token`, `rrn` and similar columns are indexed for lookups from integrations.
- **Work queues:** partial indexes cover open payments, open applications, due instalments, KYC reviews due and active holds.

## 11. CDC readiness
- **Server settings:** `wal_level = logical`, `max_replication_slots`, `max_wal_senders` (see `docker-compose.yml`).
- **Publications:** one per database, `pub_<system>_cdc FOR TABLES IN SCHEMA core WITH (publish_via_partition_root = true)`. New tables in `core` are included automatically. Partition changes are published under the parent table name.
- **Replica identity:** every table has a primary key, so `REPLICA IDENTITY DEFAULT` gives full keys on UPDATE / DELETE.
- **Soft deletes in the stream:** they arrive as UPDATEs with `is_deleted = true`. Physical DELETE events occur only for DBA purges.
- **Consumers:** create one replication slot per consumer, e.g. Debezium or Databricks Lakeflow Connect. Monitor slot lag, because an abandoned slot retains WAL indefinitely.
- **Lineage:** `updated_at` and `row_version` allow incremental (non-CDC) extraction as a fallback.

## 12. Security and privacy notes
- **PCI DSS:** no clear PAN, CVV or PIN data is stored. Cards hold only a vault token, a masked PAN and a keyed hash.
- **Personal data** (FİN, VÖEN, names, addresses, phones, documents) falls under the Law on Personal Data. Recommendations:
  - grant `core` table access through roles per application;
  - mask or tokenise personal identifiers in non-production copies;
  - document retention per table, as with `party_document.retention_until`.
- **KYC documents** live in object storage (`storage_uri`) with a SHA-256 integrity hash. The database never stores the binaries.

## 13. Testing
| File | What it checks |
|---|---|
| `tests/00_structure_checks.sql` | run in every DB; checks PKs, audit / no-delete triggers, standard columns, publication membership, FK indexes, table comments |
| `tests/cbs_smoke_test.sql` | audit columns, status history incl. reason, `row_version`, partition routing, delete block, soft delete, CIF / IBAN validation |
| `tests/pay_smoke_test.sql` | payment status events, budget-payment rule, card status history, card-transaction partition |
| `tests/los_smoke_test.sql` | credit-application and loan status history, credit review, repayment allocation, generated totals |
| mapping validation (`generator/mapping.py`) | every MVM attribute exactly once in the mapping, valid statuses, referenced source columns exist |
| `tests/unit/` (pytest) | generator logic without a database: SQL splitting, mapping rules and validation, statistics, DBML, links |

The smoke tests run inside a transaction and roll back, so they leave no data behind. `python -m generator test` runs all of them, plus the mapping validation and a relative-link check. `uv run pytest` runs the unit tests.

After every DDL change, run `python -m generator regenerate-all`. In one command it does five things (the fifth is a relative-link check):
1. redeploys the databases;
2. runs the tests;
3. rebuilds the mapping;
4. regenerates the logical sections, DBML files, physical ERDs, dictionary and coverage statistics;
5. checks that every relative link in the Markdown documents resolves.

This way the documents cannot diverge from the DDL.

<!-- BEGIN TRACEABILITY -->
## Traceability

<!-- Generated by python -m generator docs. -->

| System | Conceptual | Logical | Physical | Dictionary | Lineage |
|---|---|---|---|---|---|
| `mdm_db` Reference / MDM | [conceptual model](../conceptual/conceptual_model.md) | [mdm.md](../logical/mdm.md) | [DDL](mdm_db/) · [DBML](mdm_db/mdm_db.dbml) · [ERD](mdm_db/erd.md) | [mdm_db.md](../../dictionary/mdm_db.md) · [csv](../../dictionary/mdm_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 209 MVM attributes sourced from `mdm_db` |
| `crm_db` CRM / KYC Onboarding | [conceptual model](../conceptual/conceptual_model.md) | [crm.md](../logical/crm.md) | [DDL](crm_db/) · [DBML](crm_db/crm_db.dbml) · [ERD](crm_db/erd.md) | [crm_db.md](../../dictionary/crm_db.md) · [csv](../../dictionary/crm_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 236 MVM attributes sourced from `crm_db` |
| `cbs_db` Core Banking (CIF + deposits) | [conceptual model](../conceptual/conceptual_model.md) | [cbs.md](../logical/cbs.md) | [DDL](cbs_db/) · [DBML](cbs_db/cbs_db.dbml) · [ERD](cbs_db/erd.md) | [cbs_db.md](../../dictionary/cbs_db.md) · [csv](../../dictionary/cbs_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 589 MVM attributes sourced from `cbs_db` |
| `pay_db` Payments & Cards | [conceptual model](../conceptual/conceptual_model.md) | [pay.md](../logical/pay.md) | [DDL](pay_db/) · [DBML](pay_db/pay_db.dbml) · [ERD](pay_db/erd.md) | [pay_db.md](../../dictionary/pay_db.md) · [csv](../../dictionary/pay_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 445 MVM attributes sourced from `pay_db` |
| `los_db` Loan Origination & Servicing | [conceptual model](../conceptual/conceptual_model.md) | [los.md](../logical/los.md) | [DDL](los_db/) · [DBML](los_db/los_db.dbml) · [ERD](los_db/erd.md) | [los_db.md](../../dictionary/los_db.md) · [csv](../../dictionary/los_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 438 MVM attributes sourced from `los_db` |
| `chn_db` Digital & Branch Channels | [conceptual model](../conceptual/conceptual_model.md) | [chn.md](../logical/chn.md) | [DDL](chn_db/) · [DBML](chn_db/chn_db.dbml) · [ERD](chn_db/erd.md) | [chn_db.md](../../dictionary/chn_db.md) · [csv](../../dictionary/chn_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 149 MVM attributes sourced from `chn_db` |

Lineage rules and coverage: [mapping/README.md](../../mapping/README.md) · deliberate deviations from the MVM: [overrides/README.md](../../overrides/README.md) · MVM source description: [source/mvm_model.md](../../source/mvm_model.md)
<!-- END TRACEABILITY -->
