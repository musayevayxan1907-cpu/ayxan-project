# Overrides — deliberate deviations from the Databricks Banking MVM

[← README](../README.md) · [MVM model description](../source/mvm_model.md) · [Source systems](../source/source_systems.md) · [Mapping](../mapping/README.md)

The MVM is an AI-generated, US-centric analytical model. The OLTP sources in this repository serve an **Azerbaijani retail bank**, so in several places we deliberately model things differently.

Each override below states:
- which MVM element it concerns;
- what we decided, and why;
- how the decision shows up in [mapping/mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) (`mapping_status` / `transformation`).

Grep the CSV for the keywords in the last column to find the affected rows.

## Summary
| ID | Topic | MVM element(s) | Decision | Mapping effect |
|---|---|---|---|---|
| OV-01 | Source of truth | model.json vs schema DDL | `model.json` is authoritative for names and types | FK names follow model.json |
| OV-02 | Scope | 17 domains; trade finance in `loan` | 6 domains; `lc`, `lc_drawing`, `documentary_collection`, `bank_guarantee`, `trade_document` excluded | `no_source` "Out of scope: trade finance…" |
| OV-03 | Normalisation | wide MVM tables | 3NF OLTP; one MVM table built from several source tables and vice versa | `mapped` "joined from …" |
| OV-04 | Keys | `*_id` BIGINT surrogates and FKs | generated / resolved in the lakehouse from source keys or business keys | `derived` "Surrogate key…", "Resolve … by …" |
| OV-05 | Analytics | CLTV, scores, bands, averages, counts, utilisation | computed in the lakehouse, not stored in OLTP | `derived` |
| OV-06 | Party identifiers | SSN / EIN / TIN, DUNS, national id | FİN (persons) and VÖEN (taxpayers); DUNS not used | `mapped` to `fin` / `voen`; DUNS `no_source` |
| OV-07 | Deposit insurance | FDIC flags / categories / amounts | ADIF (Azerbaijan Deposit Insurance Fund) flag; insured amounts derived | `fdic_*` → `is_adif_insured` / derived |
| OV-08 | Payment rails | ACH, Fedwire, IMAD / OMAD, SEC code, ABA routing number | AZIPS (RTGS), XÖHKS (net clearing), CBAR IPS (instant), SWIFT; CBAR 6-digit bank code | ACH / Fedwire `no_source`; routing → `bank_code` |
| OV-09 | Regulatory reporting | CTR, SAR | threshold reporting and STRs to the Financial Monitoring Service (`is_fms_reportable`, `str_filed`) | `ctr_*` / `sar_*` mapped to FMS fields |
| OV-10 | Sanctions lists | OFAC-centric fields | UN, domestic (FMS) list, EU, OFAC, UK lists in `screening_list` | `ofac_sanctions_flag` → generic sanctioned flag; OFAC blocking `no_source` |
| OV-11 | US tax / consumer regulation | FATCA, W-8 / W-9, Reg DD / Reg E, escheatment, call reports, CCAR / DFAST, BSA designation | not applicable in Azerbaijan; not captured | `no_source` "… not applicable" |
| OV-12 | Credit-risk standard | CECL stages, TDR | IFRS 9 stage + CBAR asset classification (standard / watch / substandard / doubtful / loss); forbearance flag; provisions under both bases | `cecl_*` → IFRS 9 stage; `is_tdr` → `is_forbearance` |
| OV-13 | Collateral perfection | UCC filing / expiry | state registries: real estate, movable-property pledge, vehicles | `ucc_filing_number` → `registry_number`; `ucc_expiration_date` `no_source` |
| OV-14 | PCI DSS | `card_number`, `cvv_hash` | only token, masked PAN and keyed PAN hash stored; CVV never stored | `card_number` → `masked_pan`; `cvv_hash` `no_source` |
| OV-15 | KYC status vocabulary | `party.kyc_status` and `kyc_record.kyc_status` use different value sets | one bank-wide code list `lkp_kyc_status`, value-mapped to each MVM set | `mapped` with value mapping |
| OV-16 | Single jurisdiction | jurisdiction / country / currency / calendar FKs of bank-operated objects | AZE / AZN / `AZ_BANKING` constants (the bank operates under one jurisdiction) | `derived` "(constant)" |
| OV-17 | MVM modelling defects | see below | handled explicitly | see below |
| OV-18 | Risk-engine outputs | PD, LGD, RWA, ECL model metadata | belong to the out-of-scope `risk` domain; ECL amounts imported into `loan_provision` | `no_source` |
| OV-19 | General ledger | GL account / journal / subledger FKs | `ledger` domain out of scope; OLTP keeps `gl_code` (CBAR chart of accounts) | FK `no_source`; `gl_account_code` mapped where held |
| OV-20 | Periodic credit review | `loan.credit_review` | new OLTP table `los_db.credit_review` (approved 2026-11-20) | `mapped` |
| OV-21 | House-keeping columns | `created_timestamp`, `last_modified_timestamp`, `version_number` … | standard OLTP columns `created_at`, `updated_at`, `row_version` …; history through CDC and status-history tables | `mapped` "Standard audit column" |

## OV-17 — MVM modelling defects found while mapping
| MVM element | Problem | Handling |
|---|---|---|
| `customer.party_address.contact_type`, `contact_value` | contact attributes on the address table (and `contact_value` typed DECIMAL in the DDL) | `no_source`; contacts mapped in `customer.party_contact` |
| `customer.party.kyc_status` vs `customer.kyc_record.kyc_status` | conflicting value sets | OV-15 |
| `loan.guarantee.guarantee_party_id` and `guarantee_guarantor_party_id` | both described as the guarantor | both derived from `los_db.guarantee.guarantor_cif_no` |
| `customer.corporate_profile.parent_party_id` / `primary_corporate_party_id` | parent vs own party easily confused | parent from `customer_relationship` (PARENT_COMPANY), own from `customer_id` |
| `customer.segment` | segment definition mixed with per-party assignment attributes | definition from `crm_db.segment`, assignment attributes from `crm_db.customer_segment_assignment` |
| Catalog name `banking_ecm` in the MVM DDL | MVM folder uses the ECM catalog name | not relevant for the OLTP sources |
| 155 FK names / 133 types differ between model.json and the DDL | inconsistent artefacts | OV-01 |

## Not overrides, but open points
- IPS alias types: to be confirmed against the CBAR IPS rulebook.
- Azerbaijani terms: to be reviewed by compliance / legal.

Both are tracked in [PROGRESS.md](../PROGRESS.md).

<!-- BEGIN TRACEABILITY -->
## Traceability

<!-- Generated by python -m generator docs. -->

| System | Conceptual | Logical | Physical | Dictionary | Lineage |
|---|---|---|---|---|---|
| `mdm_db` Reference / MDM | [conceptual model](../models/conceptual/conceptual_model.md) | [mdm.md](../models/logical/mdm.md) | [DDL](../models/physical/mdm_db/) · [DBML](../models/physical/mdm_db/mdm_db.dbml) · [ERD](../models/physical/mdm_db/erd.md) | [mdm_db.md](../dictionary/mdm_db.md) · [csv](../dictionary/mdm_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 209 MVM attributes sourced from `mdm_db` |
| `crm_db` CRM / KYC Onboarding | [conceptual model](../models/conceptual/conceptual_model.md) | [crm.md](../models/logical/crm.md) | [DDL](../models/physical/crm_db/) · [DBML](../models/physical/crm_db/crm_db.dbml) · [ERD](../models/physical/crm_db/erd.md) | [crm_db.md](../dictionary/crm_db.md) · [csv](../dictionary/crm_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 236 MVM attributes sourced from `crm_db` |
| `cbs_db` Core Banking (CIF + deposits) | [conceptual model](../models/conceptual/conceptual_model.md) | [cbs.md](../models/logical/cbs.md) | [DDL](../models/physical/cbs_db/) · [DBML](../models/physical/cbs_db/cbs_db.dbml) · [ERD](../models/physical/cbs_db/erd.md) | [cbs_db.md](../dictionary/cbs_db.md) · [csv](../dictionary/cbs_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 589 MVM attributes sourced from `cbs_db` |
| `pay_db` Payments & Cards | [conceptual model](../models/conceptual/conceptual_model.md) | [pay.md](../models/logical/pay.md) | [DDL](../models/physical/pay_db/) · [DBML](../models/physical/pay_db/pay_db.dbml) · [ERD](../models/physical/pay_db/erd.md) | [pay_db.md](../dictionary/pay_db.md) · [csv](../dictionary/pay_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 445 MVM attributes sourced from `pay_db` |
| `los_db` Loan Origination & Servicing | [conceptual model](../models/conceptual/conceptual_model.md) | [los.md](../models/logical/los.md) | [DDL](../models/physical/los_db/) · [DBML](../models/physical/los_db/los_db.dbml) · [ERD](../models/physical/los_db/erd.md) | [los_db.md](../dictionary/los_db.md) · [csv](../dictionary/los_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 438 MVM attributes sourced from `los_db` |
| `chn_db` Digital & Branch Channels | [conceptual model](../models/conceptual/conceptual_model.md) | [chn.md](../models/logical/chn.md) | [DDL](../models/physical/chn_db/) · [DBML](../models/physical/chn_db/chn_db.dbml) · [ERD](../models/physical/chn_db/erd.md) | [chn_db.md](../dictionary/chn_db.md) · [csv](../dictionary/chn_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 149 MVM attributes sourced from `chn_db` |

Lineage rules and coverage: [mapping/README.md](../mapping/README.md) · deliberate deviations from the MVM: [overrides/README.md](README.md) · MVM source description: [source/mvm_model.md](../source/mvm_model.md)
<!-- END TRACEABILITY -->
