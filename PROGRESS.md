# PROGRESS — Source OLTP models (Azerbaijani retail bank → Databricks Banking MVM)

_Status date: 2026-11-20 (iteration 4: PowerShell tooling converted to Python)._

## 1. Decisions (from the user)
| # | Decision | Status |
|---|---|---|
| 1 | The CBS CIF (`cbs_db.customer`) is the system of record for customers; the CRM receives `cif_no` | ✅ confirmed 2026-11-20 |
| 2 | `cif_no` = 10 digits; `account_no` = 20-character BBAN of the AZ IBAN | ✅ confirmed 2026-11-20 |
| 3 | Add `credit_review` to `los_db` | ✅ confirmed and implemented |
| 4 | MVM source of truth = `model.json` (not the schema DDL) | ✅ confirmed 2026-11-20 |
| 5 | Dictionary format = Markdown + CSV; physical ERD = Mermaid in Markdown | ✅ confirmed 2026-11-20 |
| 6 | Mapping classification: MVM surrogate PK / in-scope FK ids → `derived`; trade finance and FKs to out-of-scope domains → `no_source` | ✅ confirmed 2026-11-20 |
| 7 | Install uv with the official installer (user profile, no admin) and Python 3.12 via `uv python install` | ✅ confirmed and done 2026-11-20 |
| 8 | `presentation/build_presentation.ps1` stays in PowerShell (it drives PowerPoint itself; not part of the generator pipeline) | ✅ confirmed 2026-11-20 |
| 9 | Generated files are written as UTF-8 **without BOM** with **LF** line endings (previously: CSV with BOM + CRLF, Markdown mixed CRLF / LF) | ✅ confirmed 2026-11-20 |
| 10 | Generated (`STORED`) columns are written in DBML as `note: 'generated (stored): <expression>'`, not as `default` | ✅ confirmed 2026-11-20 |

## 2. Open questions (not yet confirmed)
1. **IPS alias types:** mobile / FİN / VÖEN / e-mail / alias (`pay_db.ips_proxy.alias_type`) — to be confirmed against the CBAR IPS rulebook in force.
2. **Azerbaijani terms:** the terms in `dictionary/glossary-az.md` and the `name_az` values of the code lists are to be reviewed by compliance / legal.

## 3. Iteration 4 — PowerShell → Python
### What was converted
| Former PowerShell script | Python replacement (`generator/`) | Command |
|---|---|---|
| `scripts/_common.ps1` | `config.py` (.env, paths, database list), `db.py` (psycopg, psql-compatible SQL splitting, autocommit) | — |
| `scripts/deploy-all.ps1` | `deploy.py` | `python -m generator deploy [--recreate] [--only ...]` |
| `scripts/run-tests.ps1` | `sqltests.py` (+ mapping validation + link check) | `python -m generator test` |
| `scripts/build-mapping.ps1` | `mapping.py` (`parse_spec`, `build_rows`) | `python -m generator mapping` |
| `tests/validate_mapping.ps1` | `mapping.py` (`validate_rows`) — runs after every build | `python -m generator mapping` / `test` |
| `scripts/generate-docs.ps1` | `catalog.py`, `docs.py`, `dictionary.py`, `dbml.py`, `textutil.py` | `python -m generator docs` |
| `scripts/regenerate-all.ps1` | `cli.py` | `python -m generator regenerate-all [--no-deploy]` |
| — (new) | `links.py` — relative-link checker | `python -m generator links` |

Notes:
- The request named `scripts/generate-logical-docs.ps1`. That script had already been renamed and extended to `scripts/generate-docs.ps1` in iteration 3, so that is the one converted.
- **New files:**
  - `pyproject.toml` and `uv.lock` (psycopg 3.3.9, pytest 9.2.0; Python ≥ 3.11);
  - `tests/unit/` with 21 pytest tests;
  - `.env.example`, updated: `PSQL_PATH` is now legacy-only;
  - `.gitignore`, updated: `.venv/`, `__pycache__/`, `.pytest_cache/`, `*.egg-info/`.
- **No psql needed:** the generator connects with psycopg. SQL files are split into statements the way psql does it (quotes, dollar quotes, comments) and run one by one in autocommit mode.
- **Cross-platform:** all paths use pathlib, and all files are UTF-8 without BOM with LF line endings. Input files with a BOM are still read correctly.
- **Old scripts moved:** after verification the old scripts were moved to `scripts/legacy/`.
  - Minimal path fixes were made so that they still find the repository root.
  - Their syntax was checked (0 parse errors), but they were **not re-run**, because a run would rewrite the outputs in the old byte format.

### PowerShell behaviour reproduced on purpose (so that outputs stay identical)
- Case-insensitive regexes (`-match`, `-like`, `-replace`), `Group-Object` first-appearance order, and `Sort-Object -Unique` ordering (Windows string comparison).
- The tie order of `Sort-Object Count -Descending`. PowerShell 5.1 uses .NET Framework's **unstable** quicksort, so groups with equal counts come out in algorithm-specific order. It is ported 1:1 in `textutil.ps_sort_by_count_desc`. Without it, 33 rows of the table-level lineage in `mapping/README.md` changed order (same numbers, different order of equal-count entries).

## 4. Verified (iteration 4; temporary PostgreSQL 18.7, port 55432, Python 3.12.16, 2026-11-20)
- ✅ **`python -m generator regenerate-all`** runs end to end. It was run twice: once before and once after the final code changes, both times including a full redeploy.
  - Deploy: 6 databases.
  - Structure checks: 152 tables (20 + 23 + 39 + 26 + 30 + 14), all PASS.
  - Smoke tests: CBS, PAY and LOS all PASS.
  - Mapping build: 0 errors.
  - Mapping validation: PASSED.
  - Documents: regenerated.
  - Links: 0 broken.
- ✅ **Same results as the PowerShell version:**
  - 6 databases and 152 tables;
  - **3,535** mapping rows: **mapped 1,358 / derived 832 / no_source 1,345**;
  - the same `no_source` reason breakdown (720 / 298 / 253 / 42 / 32).
- ✅ **`uv run pytest`: 21 passed.** The tests cover:
  - SQL splitting (including the real conventions file);
  - the mapping rules engine, spec errors and mapping validation;
  - coverage statistics and `no_source` reasons;
  - logical types and DBML generated columns;
  - marker sections, relative links, the link checker (incl. ignoring link syntax inside code) and ordering helpers;
  - consistency of the committed mapping (3,535 rows);
  - 0 broken links in the repository.
- ✅ **File-by-file comparison with the PowerShell outputs** (79 files: models, dictionary, mapping, source, overrides, README, PROGRESS). BOM and line endings were normalised before comparing. Result:

| Difference | Lines | Why |
|---|---:|---|
| Byte format: no BOM, LF | 7 files identical in content; all generated files affected | decision 9 |
| Header comments name the new generator (`python -m generator docs` instead of `scripts/generate-docs.ps1`) | 108 | the old script no longer generates them |
| `[DDL]()` → `[DDL](./)` in the traceability table of the 6 `erd.md` files | 12 | **bug in the old version:** .NET `MakeRelativeUri` returns an empty link for the document's own folder, and the old link checker skipped empty links. The new link checker reports empty links. |
| Generated columns in DBML: `cbs_db` `account_fee.net_amount`, `los_db` `repayment_schedule.total_due` and `write_off.total_amount`, `chn_db` `interaction.duration_seconds` | 4 | **two bugs in the old version:** generated expressions were written as `default`, and the multi-line expression of `duration_seconds` was lost because psql's `-A` output splits multi-line values into separate lines. Fixed per decision 10. |
| Everything else | 0 | identical |

### Bugs found and fixed during iteration 4
1. The empty `[DDL]()` link (see above).
2. Generated-column expressions were mislabelled as defaults, and one was lost (see above).
3. The new link checker first counted link syntax inside inline code (e.g. a quoted `[DDL]()`) as a link. Fixed: fenced code blocks and inline code spans are ignored.
4. `source/mvm_attributes.csv` (an input, exported by PowerShell in iteration 3) was still BOM + CRLF. It was converted to UTF-8 without BOM + LF; its content is identical (3,535 rows).
5. Windows PowerShell 5.1 reads BOM-less `.ps1` files as ANSI. This was already handled in iteration 3, and it does not apply to the Python code.

## 5. Earlier iterations (summary)
- **Iteration 1–2:**
  - 6 PostgreSQL 18 source databases, created with DDL;
  - conceptual, logical and physical models;
  - Azerbaijani glossary;
  - CDC publications, audit / soft-delete / status-history conventions;
  - SQL tests.
- **Iteration 3:**
  - structure adapted to the teacher's example (`models/`, `dictionary/`, `mapping/`, `overrides/`, `source/`);
  - `credit_review` added;
  - MVM → OLTP mapping for all 3,535 attributes;
  - generated dictionary, DBML, physical ERDs, traceability tables and coverage statistics;
  - 21 overrides documented;
  - 243 rule-based FK resolutions and 106 secondary-table mappings reviewed one by one, with 12 semantic corrections.

## 6. NOT verified (visual / external)
- ⚠️ **Mermaid diagrams were not visually checked.** No renderer is available; only the syntax was checked. Affected:
  - `models/conceptual/conceptual_model.md`;
  - `source/source_systems.md`;
  - the 6 logical ERDs and the 6 physical ERDs.
- ⚠️ **The DBML files were not validated by a DBML parser** or by dbdiagram.io. This includes the new `note` form of the generated columns.
- ⚠️ **`docker-compose.yml` was not run** (no Docker on this machine).
- ⚠️ **The Python generator was run only on Windows.** It contains no Windows-specific code (pathlib, UTF-8, LF, psycopg), but it was not executed on Linux or macOS.
- ⚠️ **The legacy PowerShell scripts were not re-run** after being moved to `scripts/legacy/` (only their syntax was checked).
- ⚠️ **The mapping has not been reviewed by a business / domain expert.**

## 7. Remaining / next steps
1. **Value mappings:** 270 mapping rows are marked "value mapping (source code list -> MVM valid values)". The value-level tables are not yet written down.
2. **Visual review:** view the Mermaid diagrams in VS Code / GitHub and the DBML files in dbdiagram.io.
3. **Business review** of the mapping, especially the 720 attributes "not captured in the OLTP sources".
4. **Open questions:** answer the two questions in §2.
5. **Partition maintenance:** partitions exist up to 2027-12; from 2028 onward, `core.ensure_monthly_partitions` must be called.
6. **Optional:** run `uv run pytest` and `python -m generator regenerate-all` once on Linux / macOS, or in CI.

## 8. Temporary files and processes
- The temporary PostgreSQL server (port 55432) has been stopped, and its binaries and data were deleted from the scratchpad. The baseline copy and the comparison script in the scratchpad were deleted too.
- **Installed on this machine (user profile, by decision 7):**
  - uv 0.13.9 in `%USERPROFILE%\.local\bin`;
  - Python 3.12.16 managed by uv;
  - the project virtual environment `.venv/` (git-ignored).
- **To verify again:**
  1. `uv sync`;
  2. copy `.env.example` to `.env` and set the passwords;
  3. start PostgreSQL 18;
  4. `uv run python -m generator regenerate-all`;
  5. `uv run pytest`.

<!-- BEGIN TRACEABILITY -->
## Traceability

<!-- Generated by python -m generator docs. -->

| System | Conceptual | Logical | Physical | Dictionary | Lineage |
|---|---|---|---|---|---|
| `mdm_db` Reference / MDM | [conceptual model](models/conceptual/conceptual_model.md) | [mdm.md](models/logical/mdm.md) | [DDL](models/physical/mdm_db/) · [DBML](models/physical/mdm_db/mdm_db.dbml) · [ERD](models/physical/mdm_db/erd.md) | [mdm_db.md](dictionary/mdm_db.md) · [csv](dictionary/mdm_db.csv) | [mvm_to_oltp_mapping.csv](mapping/mvm_to_oltp_mapping.csv) — 209 MVM attributes sourced from `mdm_db` |
| `crm_db` CRM / KYC Onboarding | [conceptual model](models/conceptual/conceptual_model.md) | [crm.md](models/logical/crm.md) | [DDL](models/physical/crm_db/) · [DBML](models/physical/crm_db/crm_db.dbml) · [ERD](models/physical/crm_db/erd.md) | [crm_db.md](dictionary/crm_db.md) · [csv](dictionary/crm_db.csv) | [mvm_to_oltp_mapping.csv](mapping/mvm_to_oltp_mapping.csv) — 236 MVM attributes sourced from `crm_db` |
| `cbs_db` Core Banking (CIF + deposits) | [conceptual model](models/conceptual/conceptual_model.md) | [cbs.md](models/logical/cbs.md) | [DDL](models/physical/cbs_db/) · [DBML](models/physical/cbs_db/cbs_db.dbml) · [ERD](models/physical/cbs_db/erd.md) | [cbs_db.md](dictionary/cbs_db.md) · [csv](dictionary/cbs_db.csv) | [mvm_to_oltp_mapping.csv](mapping/mvm_to_oltp_mapping.csv) — 589 MVM attributes sourced from `cbs_db` |
| `pay_db` Payments & Cards | [conceptual model](models/conceptual/conceptual_model.md) | [pay.md](models/logical/pay.md) | [DDL](models/physical/pay_db/) · [DBML](models/physical/pay_db/pay_db.dbml) · [ERD](models/physical/pay_db/erd.md) | [pay_db.md](dictionary/pay_db.md) · [csv](dictionary/pay_db.csv) | [mvm_to_oltp_mapping.csv](mapping/mvm_to_oltp_mapping.csv) — 445 MVM attributes sourced from `pay_db` |
| `los_db` Loan Origination & Servicing | [conceptual model](models/conceptual/conceptual_model.md) | [los.md](models/logical/los.md) | [DDL](models/physical/los_db/) · [DBML](models/physical/los_db/los_db.dbml) · [ERD](models/physical/los_db/erd.md) | [los_db.md](dictionary/los_db.md) · [csv](dictionary/los_db.csv) | [mvm_to_oltp_mapping.csv](mapping/mvm_to_oltp_mapping.csv) — 438 MVM attributes sourced from `los_db` |
| `chn_db` Digital & Branch Channels | [conceptual model](models/conceptual/conceptual_model.md) | [chn.md](models/logical/chn.md) | [DDL](models/physical/chn_db/) · [DBML](models/physical/chn_db/chn_db.dbml) · [ERD](models/physical/chn_db/erd.md) | [chn_db.md](dictionary/chn_db.md) · [csv](dictionary/chn_db.csv) | [mvm_to_oltp_mapping.csv](mapping/mvm_to_oltp_mapping.csv) — 149 MVM attributes sourced from `chn_db` |

Lineage rules and coverage: [mapping/README.md](mapping/README.md) · deliberate deviations from the MVM: [overrides/README.md](overrides/README.md) · MVM source description: [source/mvm_model.md](source/mvm_model.md)
<!-- END TRACEABILITY -->
