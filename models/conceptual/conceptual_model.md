# Conceptual model

[← README](../../README.md) · [Source systems](../../source/source_systems.md) · Logical models: [mdm](../logical/mdm.md) · [crm](../logical/crm.md) · [cbs](../logical/cbs.md) · [pay](../logical/pay.md) · [los](../logical/los.md) · [chn](../logical/chn.md) · [Physical model](../physical/README.md) · [Dictionary](../../dictionary/) · [AZ glossary](../../dictionary/glossary-az.md)

> **Not visually checked:** the Mermaid diagram below was validated only syntactically (no renderer available). View it in the VS Code Markdown preview or on GitHub.

The conceptual model describes **what the bank needs to know**, independent of systems, keys or data types. It is the common language between business, the six source systems and the Databricks MVM.

## 1. Subject areas
| Subject area | Core concepts | Implemented in |
|---|---|---|
| **Party & Customer** | Party, Customer, Prospect, Party Relationship, Identity Document, Address, Contact | cbs (CIF), crm (prospects) |
| **Onboarding & Compliance** | Onboarding Case, KYC Record, KYC Review, Screening, Customer Risk Rating, Consent, Segment | crm |
| **Deposit Products & Accounts** | Product, Account, Account Holding, Balance, Posting, Hold, Limit, Overdraft, Interest, Fee, Standing Order, Direct-Debit Mandate, Statement | cbs (+ mdm product catalogue) |
| **Payments** | Payment Order, Payment Rail, Interbank Message, Clearing, Return, Beneficiary, Alias, FX Conversion, Reconciliation | pay |
| **Cards** | Card Product, Card, Card Transaction, Merchant, Terminal | pay |
| **Lending** | Credit Application, Credit Decision, Credit-History Inquiry, Facility, Loan, Repayment Schedule, Disbursement, Repayment, Collateral, Guarantee, Covenant, Credit Review, Modification, Delinquency, Provision, Write-off | los |
| **Channels** | Channel, Branch, Employee, ATM, Digital User, Device, Session, Interaction | chn |
| **Reference** | Currency, Country, Region, Bank, Exchange Rate, Rate Benchmark, Calendar, Industry, Product Type | mdm |

## 2. Core concept map
```mermaid
erDiagram
    PARTY ||--o| CUSTOMER : "becomes"
    PARTY ||--o{ PARTY_RELATIONSHIP : "is related through"
    PARTY ||--o{ IDENTITY_DOCUMENT : "is identified by"
    PROSPECT |o--o| CUSTOMER : "converts to"
    PROSPECT ||--o{ ONBOARDING_CASE : "applies via"
    CUSTOMER ||--o{ ONBOARDING_CASE : "requests products via"
    ONBOARDING_CASE ||--o{ KYC_RECORD : "produces"
    CUSTOMER ||--o{ KYC_RECORD : "is due-diligenced in"
    CUSTOMER ||--o{ SCREENING : "is screened in"
    CUSTOMER ||--o{ RISK_RATING : "is rated by"
    CUSTOMER }o--o{ SEGMENT : "belongs to"
    CUSTOMER ||--o{ CONSENT : "grants"

    PRODUCT ||--o{ ACCOUNT : "is sold as"
    PRODUCT ||--o{ LOAN : "is sold as"
    PRODUCT ||--o{ CARD : "is sold as"
    CUSTOMER }o--o{ ACCOUNT : "holds (account holding)"
    ACCOUNT ||--o{ POSTING : "is debited / credited by"
    ACCOUNT ||--o{ HOLD : "is blocked by"
    ACCOUNT ||--o{ STANDING_ORDER : "funds"
    ACCOUNT ||--o{ DIRECT_DEBIT_MANDATE : "authorises"

    CUSTOMER ||--o{ PAYMENT_ORDER : "initiates"
    PAYMENT_ORDER }o--|| PAYMENT_RAIL : "is settled via"
    PAYMENT_ORDER ||--o{ POSTING : "results in"
    CARD }o--|| ACCOUNT : "draws on"
    CARD ||--o{ CARD_TRANSACTION : "generates"
    MERCHANT ||--o{ CARD_TRANSACTION : "accepts"
    CARD_TRANSACTION ||--o| POSTING : "results in"

    CUSTOMER ||--o{ CREDIT_APPLICATION : "applies for"
    CREDIT_APPLICATION ||--o{ CREDIT_DECISION : "is decided by"
    CREDIT_APPLICATION ||--o| FACILITY : "is approved as"
    FACILITY ||--o{ LOAN : "is drawn as"
    LOAN ||--o{ REPAYMENT : "is repaid by"
    LOAN }o--o{ COLLATERAL : "is secured by"
    LOAN ||--o{ GUARANTEE : "is guaranteed by"
    FACILITY ||--o{ CREDIT_REVIEW : "is periodically reviewed in"
    LOAN ||--o{ POSTING : "disburses / collects via"

    CHANNEL ||--o{ INTERACTION : "hosts"
    BRANCH ||--o{ ACCOUNT : "is branch of record for"
    CUSTOMER ||--o{ DIGITAL_USER : "enrols as"
    DIGITAL_USER ||--o{ SESSION : "opens"
    SESSION ||--o{ PAYMENT_ORDER : "captures"
    CUSTOMER ||--o{ INTERACTION : "contacts the bank in"
```

## 3. Concept definitions
| Concept | Definition | System of record | Business identifier |
|---|---|---|---|
| Party | Any natural or legal person the bank knows about (customer, UBO, guarantor, payee …). | cbs (customers), inline elsewhere | FİN / VÖEN / document |
| Customer | A party with a contractual relationship; the golden record. Natural person, individual entrepreneur or legal entity. | cbs | `cif_no` |
| Prospect | A potential customer before a CIF exists. | crm | `prospect_no` |
| Party relationship | Ownership, control, representation or family link between parties (UBO, director, signatory, guardian). | cbs | — |
| Onboarding case | The workflow that brings a new customer or product into the bank. | crm | `case_no` |
| KYC record | The due-diligence state of a customer (simplified / standard / enhanced), with its evidence and next review date. | crm | `kyc_ref` |
| Screening | A check of a person, or of a payment party, against sanctions / PEP / adverse-media lists. | crm (customers), pay (payments) | `screening_ref` |
| Customer risk rating | The AML risk level assigned to a customer at a point in time. | crm | `rating_ref` |
| Consent | A customer's permission for a data use (personal data, credit bureau, marketing …). | crm | `consent_ref` |
| Product | A sellable product from the bank catalogue (deposit, loan, card, service). | mdm (catalogue), cbs / los / pay (parameters) | `product_type_code` |
| Account | A customer deposit, current or card account in a currency. | cbs | `account_no` / IBAN |
| Posting | A booked debit or credit on an account; immutable. | cbs | `transaction_ref` |
| Hold | A blocked amount or arrest on an account (authorisation, court / tax order, AML). | cbs | `hold_ref` |
| Payment order | An instruction to move money between accounts, inside or outside the bank. | pay | `payment_order_ref` |
| Payment rail | A payment system used to settle payments (AZIPS, XÖHKS, IPS, SWIFT, on-us, card scheme). | pay | `rail_code` |
| Card | A payment card issued on an account (only a token is held). | pay | `card_token` |
| Card transaction | An authorisation / clearing / settlement of a card payment where the bank is issuer or acquirer. | pay | `card_transaction_ref` |
| Merchant | A business accepting cards through the bank (acquiring). | pay | `merchant_code` |
| Credit application | A request for credit and its assessment. | los | `application_no` |
| Facility | An approved credit limit / commitment. | los | `facility_no` |
| Loan | A booked credit contract with its balances, schedule and status. | los | `loan_account_no` |
| Collateral | An asset pledged as security, registered in a state registry. | los | `collateral_ref` |
| Guarantee | A third-party undertaking to repay on the borrower's behalf. | los | `guarantee_ref` |
| Credit review | A periodic or triggered re-assessment of an existing facility / loan: rating, CBAR classification and IFRS 9 stage before and after, committee decision. | los | `review_ref` |
| Channel | A way customers reach the bank (branch, ATM, internet / mobile banking, contact centre, API). | chn | `channel_code` |
| Branch | An organisational unit serving customers. | chn | `branch_code` |
| Digital user / session | An internet / mobile banking enrolment, and one authenticated visit. | chn | `login_name` / `session_ref` |
| Interaction | Any customer contact (visit, call, chat, complaint). | chn | `interaction_ref` |
| Currency / country / region / bank / rate / calendar | Shared reference data. | mdm | ISO / CBAR codes |

## 4. Key business rules (conceptual)
1. A customer has exactly **one CIF** bank-wide. Duplicates are merged (`MERGED`), never deleted.
2. A natural person is identified by **FİN**; a legal entity or individual entrepreneur by **VÖEN**.
3. Every account has exactly one **primary owner**, and any number of joint owners, signatories or attorneys.
4. Every money movement on a customer account is a **posting in the core banking system**. Postings are never changed; errors are reversed.
5. A customer may hold only products whose **KYC level** they satisfy. A KYC record must be reviewed before its next-review date.
6. Every payment carries a **purpose**. Payments to the state budget carry **budget classification** and **budget level codes**.
7. A loan is classified both by **CBAR asset-quality category** and by **IFRS 9 stage**, and provisioned under both bases.
8. Every interaction, payment and application records the **channel** (and branch / employee where assisted) it came from.

<!-- BEGIN TRACEABILITY -->
## Traceability

<!-- Generated by python -m generator docs. -->

| System | Conceptual | Logical | Physical | Dictionary | Lineage |
|---|---|---|---|---|---|
| `mdm_db` Reference / MDM | [conceptual model](conceptual_model.md) | [mdm.md](../logical/mdm.md) | [DDL](../physical/mdm_db/) · [DBML](../physical/mdm_db/mdm_db.dbml) · [ERD](../physical/mdm_db/erd.md) | [mdm_db.md](../../dictionary/mdm_db.md) · [csv](../../dictionary/mdm_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 209 MVM attributes sourced from `mdm_db` |
| `crm_db` CRM / KYC Onboarding | [conceptual model](conceptual_model.md) | [crm.md](../logical/crm.md) | [DDL](../physical/crm_db/) · [DBML](../physical/crm_db/crm_db.dbml) · [ERD](../physical/crm_db/erd.md) | [crm_db.md](../../dictionary/crm_db.md) · [csv](../../dictionary/crm_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 236 MVM attributes sourced from `crm_db` |
| `cbs_db` Core Banking (CIF + deposits) | [conceptual model](conceptual_model.md) | [cbs.md](../logical/cbs.md) | [DDL](../physical/cbs_db/) · [DBML](../physical/cbs_db/cbs_db.dbml) · [ERD](../physical/cbs_db/erd.md) | [cbs_db.md](../../dictionary/cbs_db.md) · [csv](../../dictionary/cbs_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 589 MVM attributes sourced from `cbs_db` |
| `pay_db` Payments & Cards | [conceptual model](conceptual_model.md) | [pay.md](../logical/pay.md) | [DDL](../physical/pay_db/) · [DBML](../physical/pay_db/pay_db.dbml) · [ERD](../physical/pay_db/erd.md) | [pay_db.md](../../dictionary/pay_db.md) · [csv](../../dictionary/pay_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 445 MVM attributes sourced from `pay_db` |
| `los_db` Loan Origination & Servicing | [conceptual model](conceptual_model.md) | [los.md](../logical/los.md) | [DDL](../physical/los_db/) · [DBML](../physical/los_db/los_db.dbml) · [ERD](../physical/los_db/erd.md) | [los_db.md](../../dictionary/los_db.md) · [csv](../../dictionary/los_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 438 MVM attributes sourced from `los_db` |
| `chn_db` Digital & Branch Channels | [conceptual model](conceptual_model.md) | [chn.md](../logical/chn.md) | [DDL](../physical/chn_db/) · [DBML](../physical/chn_db/chn_db.dbml) · [ERD](../physical/chn_db/erd.md) | [chn_db.md](../../dictionary/chn_db.md) · [csv](../../dictionary/chn_db.csv) | [mvm_to_oltp_mapping.csv](../../mapping/mvm_to_oltp_mapping.csv) — 149 MVM attributes sourced from `chn_db` |

Lineage rules and coverage: [mapping/README.md](../../mapping/README.md) · deliberate deviations from the MVM: [overrides/README.md](../../overrides/README.md) · MVM source description: [source/mvm_model.md](../../source/mvm_model.md)
<!-- END TRACEABILITY -->
