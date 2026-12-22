# Source systems — Azerbaijani retail bank (OLTP landscape)

[← README](../README.md) · [MVM model description](mvm_model.md) · [Conceptual model](../models/conceptual/conceptual_model.md) · [Logical models](../models/logical/) · [Physical model](../models/physical/README.md) · [Mapping](../mapping/README.md) · [Overrides](../overrides/README.md)

## 1. Purpose and context
This project defines the **operational (OLTP) source systems** of a retail bank in Azerbaijan. These systems feed the Databricks *Lakehouse Industry Data Model — Banking v1, MVM* (Minimum Viable Model); the MVM itself is described in [mvm_model.md](mvm_model.md).

The MVM is an **analytical**, denormalised, US-centric model. The models in this repository are its **normalised, operational counterparts**: what the bank's own systems hold, from which the MVM tables are later built through CDC ingestion and transformation. The attribute-level lineage is in [mapping/mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv).

## 2. Scope
| In scope (MVM domains) | Out of scope |
|---|---|
| `customer`, `account`, `payment`, `loan`, `channel`, `reference` | MVM domains `asset`, `collateral`*, `compliance`, `fraud`, `investment`, `ledger`, `risk`, `security`, `trade`, `treasury`, `wealth` |
| Retail and SME banking: customers, deposits / current accounts, payments, cards, consumer / mortgage / SME loans, channels | Corporate trade finance in MVM `loan` (`lc`, `lc_drawing`, `documentary_collection`, `bank_guarantee`, `trade_document`) |
| | Lakehouse target DDL and sample data |

\* Collateral needed for lending is modelled in `los_db` and feeds MVM `loan.collateral_link`.

## 3. Source system landscape
There are six independent PostgreSQL 18 databases. **No foreign key crosses a database boundary.** Systems refer to each other only through **business keys**, exactly as separate vendor systems would.

| # | Database | System | Owns | Feeds MVM |
|---|---|---|---|---|
| 1 | `mdm_db` | Reference / MDM | currencies, countries, AZ regions, bank directory, CBAR and bank rates, benchmarks, calendars, industry codes, product catalogue | `reference` |
| 2 | `crm_db` | CRM / KYC Onboarding | prospects, onboarding cases, KYC / reviews, documents, screening, AML risk rating, segments, consents, RM assignment | `customer` (KYC, onboarding, segments, risk) |
| 3 | `cbs_db` | Core Banking (CIF + deposits) | **golden customer record (CIF)**, accounts, holders, limits, overdrafts, holds, balances, postings, interest, fees, standing orders, direct debits, statements | `customer` (party core), `account` |
| 4 | `pay_db` | Payments & Cards | payment orders (AZIPS / XÖHKS / IPS / SWIFT / on-us), messages, clearing, returns, screening, FX, cards, card transactions, merchants, reconciliation | `payment` |
| 5 | `los_db` | Loan Origination & Servicing | applications, bureau inquiries, decisions, facilities, loans, schedules, disbursements, repayments, collateral, guarantees, periodic credit reviews, restructuring, delinquency, provisions, write-offs | `loan` |
| 6 | `chn_db` | Digital & Branch Channels | channels, branches, staff, ATMs and their journal, digital users / devices / sessions / logins, interactions | `channel` |

```mermaid
flowchart LR
    subgraph REF["mdm_db · Reference / MDM"]
        MDM[(currencies · countries · regions<br/>bank directory · CBAR rates<br/>calendars · product catalogue)]
    end
    subgraph FRONT["Customer-facing"]
        CHN[(chn_db<br/>Digital & Branch Channels)]
        CRM[(crm_db<br/>CRM / KYC Onboarding)]
    end
    subgraph CORE["Product & processing"]
        CBS[(cbs_db<br/>Core Banking · CIF + deposits)]
        PAY[(pay_db<br/>Payments & Cards)]
        LOS[(los_db<br/>Loan Origination & Servicing)]
    end
    EXT{{"CBAR: AZIPS · XÖHKS · IPS<br/>SWIFT · Visa / Mastercard<br/>AKB · CBAR Credit Registry<br/>e-gov registries (FİN / VÖEN)"}}
    LH[["Databricks Lakehouse<br/>Banking MVM"]]

    CHN -- "session_ref, channel_code" --> PAY
    CHN -- "application intake" --> LOS
    CRM -- "approved case → open customer" --> CBS
    CBS -- "cif_no" --> CRM
    PAY -- "postings, holds (source_reference)" --> CBS
    LOS -- "disbursements, repayments" --> CBS
    LOS -- "outgoing disbursement" --> PAY
    PAY <--> EXT
    LOS <--> EXT
    CRM <--> EXT
    MDM -. "codes & rates" .-> CHN & CRM & CBS & PAY & LOS

    MDM & CRM & CBS & PAY & LOS & CHN == "CDC (logical replication)" ==> LH
```

> **Not visually checked:** the Mermaid diagram above was validated only syntactically.

## 4. Cross-system business keys
| Business key | Format | Mastered in | Used by |
|---|---|---|---|
| `cif_no` | 10 digits | `cbs_db.customer` | crm, pay, los, chn |
| `account_no` / `iban` | 20 chars (BBAN) / AZ IBAN (28 chars) | `cbs_db.account` | pay, los, chn |
| `case_no` (onboarding) | text | `crm_db.onboarding_case` | cbs, los, pay |
| `payment_order_ref` | ≤ 35 chars | `pay_db.payment_order` | cbs, los |
| `card_token` | vault token | `pay_db.card` | chn |
| `facility_no`, `loan_account_no`, `application_no` | text | `los_db` | cbs, pay |
| `branch_code`, `employee_code`, `channel_code`, `session_ref` | text | `chn_db` | all |
| `currency_code`, `country_code` (alpha-3), `region_code`, `bank_code` / `swift_bic`, `product_type_code`, `benchmark_code`, `calendar_code` | ISO / internal | `mdm_db` | all |
| FİN / VÖEN | 7 alphanumeric / 10 digits | state registries (stored in cbs subtypes) | crm, los, pay (as party identifiers) |

## 5. Decisions on ownership and formats
| # | Decision | Status |
|---|---|---|
| 1 | The **CBS CIF (`cbs_db.customer`) is the system of record for customers**. The CRM creates prospects and onboarding cases and receives the `cif_no` when the customer is opened. | **Confirmed by the user (2026-11-20)** |
| 2 | `cif_no` is a 10-digit number. `account_no` is the 20-character BBAN part of the AZ IBAN (enforced by `ck_account_iban_no`). | **Confirmed by the user (2026-11-20)** |
| 3 | IPS alias types (mobile, FİN, VÖEN, e-mail, alias) to be confirmed against the CBAR IPS rulebook in force. | **Open** — see [PROGRESS.md](../PROGRESS.md) |
| 4 | Azerbaijani terms in the glossary and the `name_az` values in the code lists to be reviewed by compliance / legal. | **Open** — see [PROGRESS.md](../PROGRESS.md) |
| 5 | Periodic credit reviews are captured in the new table `los_db.credit_review` (feeds MVM `loan.credit_review`). | **Confirmed by the user (2026-11-20)** — implemented |

Deliberate deviations from the MVM (US-specific attributes, PCI, single jurisdiction, …) are listed in [overrides/README.md](../overrides/README.md).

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

Lineage rules and coverage: [mapping/README.md](../mapping/README.md) · deliberate deviations from the MVM: [overrides/README.md](../overrides/README.md) · MVM source description: [source/mvm_model.md](mvm_model.md)
<!-- END TRACEABILITY -->
