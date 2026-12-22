# Business glossary — English ↔ Azerbaijani

[← README](../README.md) · [Source systems](../source/source_systems.md) · [Conceptual model](../models/conceptual/conceptual_model.md) · Data dictionaries: [mdm_db](mdm_db.md) · [crm_db](crm_db.md) · [cbs_db](cbs_db.md) · [pay_db](pay_db.md) · [los_db](los_db.md) · [chn_db](chn_db.md)

The glossary lists the business terms used in the models with their Azerbaijani equivalents.

> **Review note:** the Azerbaijani terms, and the `name_az` values in the code lists, were prepared by the modelling team. They must be **reviewed by the bank's compliance / legal function** before they are used in customer-facing or regulatory material.

## Identifiers and parties
| English | Azerbaijani | Explanation / where used |
|---|---|---|
| Personal identification number (FİN) | Fərdi identifikasiya nömrəsi (FİN) | 7-character code on the ID card / residence permit; natural key of a person — `individual_customer.fin` |
| Taxpayer identification number (VÖEN) | Vergi ödəyicisinin eyniləşdirmə nömrəsi (VÖEN) | 10 digits; entities and individual entrepreneurs — `corporate_customer.voen` |
| Customer information file (CIF) number | Müştəri nömrəsi (CIF) | bank-wide customer number — `cif_no` |
| Individual (natural person) | Fiziki şəxs | `customer_type = INDIVIDUAL` |
| Legal entity | Hüquqi şəxs | `customer_type = LEGAL_ENTITY` |
| Individual entrepreneur | Fərdi sahibkar | `customer_type = SOLE_PROPRIETOR` |
| Patronymic | Ata adı | part of the full name — `patronymic` |
| Identity card | Şəxsiyyət vəsiqəsi | `NATIONAL_ID_CARD` |
| Permanent / temporary residence permit | Daimi / müvəqqəti yaşamaq icazəsi (DYİ / MYİ) | foreigners' identity documents |
| Resident / non-resident | Rezident / qeyri-rezident | currency-regulation status — `is_resident` |
| Ultimate beneficial owner | Son benefisiar mülkiyyətçi | `relationship_type = UBO` |
| Power of attorney | Etibarnamə | `POWER_OF_ATTORNEY` |
| Politically exposed person | Siyasi xadim (PEP) | `pep_category` |
| Limited liability company (LLC) | Məhdud Məsuliyyətli Cəmiyyət (MMC) | `legal_form = LLC` |
| Open / closed joint-stock company | Açıq / Qapalı Səhmdar Cəmiyyəti (ASC / QSC) | `OJSC` / `CJSC` |

## Onboarding, KYC and compliance
| English | Azerbaijani | Explanation / where used |
|---|---|---|
| Know your customer (KYC) | Müştərini tanı (KYC) | `kyc_record` |
| Customer due diligence (simplified / standard / enhanced) | Müştəri barədə tədbirlər (sadələşdirilmiş / standart / gücləndirilmiş) | `due_diligence_level` |
| Onboarding case | Müştəri qəbulu müraciəti | `onboarding_case` |
| Sanctions screening | Sanksiya siyahıları üzrə yoxlama | `screening_check`, `sanction_screening_result` |
| Suspicious transaction report (STR) | Şübhəli əməliyyat barədə məlumat | `kyc_review_event.str_filed` |
| Financial Monitoring Service | Maliyyə Monitorinqi Xidməti | AML authority; domestic list `AZ_DOMESTIC` |
| Consent to personal data processing | Fərdi məlumatların emalına razılıq | `consent_type = PERSONAL_DATA` |
| ASAN İmza | ASAN İmza | mobile qualified e-signature — signature / authentication method |
| SİMA | SİMA | digital identity and e-signature application — signature / authentication method |
| Customer segment | Müştəri seqmenti | `segment` |
| Relationship manager | Müştəri ilə iş üzrə menecer | `rm_assignment` |

## Accounts and deposits
| English | Azerbaijani | Explanation / where used |
|---|---|---|
| Current account | Cari hesab | `account_type = CURRENT` |
| Demand deposit | Tələbli əmanət | `SAVINGS` |
| Term deposit | Müddətli əmanət | `TERM_DEPOSIT` |
| Card account | Kart hesabı | `CARD` |
| IBAN | Beynəlxalq bank hesab nömrəsi (IBAN) | `account.iban` |
| Dormant account | Passiv (hərəkətsiz) hesab | `account_status = DORMANT` |
| Arrest on account | Hesaba həbs qoyulması | `account_hold.hold_type = COURT_ORDER` |
| Enforcement officer | İcra məmuru | `account_hold.placing_authority` |
| Collection order (tax authority) | Vergi orqanının sərəncamı | `TAX_AUTHORITY` |
| Statement | Hesabdan çıxarış | `statement` |
| Standing order | Daimi ödəniş tapşırığı | `standing_order` |
| Direct-debit mandate | Birbaşa debet razılığı | `direct_debit_mandate` |
| Azerbaijan Deposit Insurance Fund (ADIF) | Azərbaycan Əmanətlərin Sığortalanması Fondu (ƏSF) | `is_adif_insured` |
| Chart of accounts balance account | Balans hesabı | `gl_code` |

## Payments and cards
| English | Azerbaijani | Explanation / where used |
|---|---|---|
| Central Bank of the Republic of Azerbaijan (CBAR) | Azərbaycan Respublikasının Mərkəzi Bankı (AMB) | regulator; operator of AZIPS, XÖHKS, IPS |
| AZIPS — real-time gross settlement system | AZIPS — real vaxt rejimində banklararası hesablaşma sistemi | `rail_code = AZIPS` |
| XÖHKS — low-value payments clearing system | XÖHKS — Xırda Ödənişlər üzrə Hesablaşma Klirinq Sistemi | `rail_code = XOHKS` |
| Instant Payment System (IPS) | Ani Ödənişlər Sistemi | `rail_code = IPS`, `ips_proxy` |
| Payment order | Ödəniş tapşırığı | `payment_order` |
| Purpose of payment | Ödənişin təyinatı | `payment_order.payment_purpose` |
| Budget classification code / budget level code | Büdcə təsnifatı kodu / büdcə səviyyə kodu | mandatory on payments to the state budget |
| Correspondent account | Müxbir hesab | `correspondent_account` |
| Beneficiary | Benefisiar / alan | `beneficiary` |
| Currency exchange | Valyuta mübadiləsi | `fx_conversion` |
| Official exchange rate | Rəsmi məzənnə | `exchange_rate.rate_type = CBAR_OFFICIAL` |
| Card | Ödəniş kartı | `card` |
| Merchant | Ticarət obyekti | `merchant` |
| ATM | Bankomat | `atm` |
| Cash-in payment terminal | Ödəniş terminalı | channel / repayment source `TERMINAL` |

## Lending
| English | Azerbaijani | Explanation / where used |
|---|---|---|
| Credit application | Kredit müraciəti | `credit_application` |
| Borrower / co-borrower / guarantor | Borcalan / birgə borcalan / zamin | `lkp_party_role` |
| Credit line | Kredit xətti | `facility` |
| Loan agreement | Kredit müqaviləsi | `loan_account.contract_no` |
| Repayment schedule | Ödəniş qrafiki | `repayment_schedule` |
| Real annual interest rate | Faktiki illik faiz dərəcəsi | `loan_account.effective_annual_rate` |
| Overdue / days past due | Vaxtı keçmiş / gecikmə günləri | `days_past_due` |
| Collateral (pledge / mortgage) | Girov / ipoteka | `collateral` |
| Restructuring | Restrukturizasiya | `loan_modification` |
| Periodic credit review | Kreditin dövri təhlili (monitorinqi) | `credit_review` |
| Asset classification: standard / under watch / substandard / doubtful / loss | Aktivlərin təsnifatı: standart / nəzarət altında / qeyri-standart / şübhəli / ümidsiz | `lkp_asset_classification` |
| Provision for loan losses | Kredit itkiləri üzrə ehtiyat | `loan_provision` |
| Write-off | Balansdan silinmə | `write_off` |
| Azerbaijan Credit Bureau (AKB) | Azərbaycan Kredit Bürosu | `bureau_code = AKB` |
| Central Credit Registry | Mərkəzi Kredit Reyestri | `bureau_code = CBAR_CCR` |
| Debt-to-income ratio | Borc yükü əmsalı (DTI) | `credit_application.dti_percent` |

## Channels and organisation
| English | Azerbaijani | Explanation / where used |
|---|---|---|
| Branch / sub-branch | Filial / şöbə | `branch.branch_type` |
| Head office | Baş ofis | `HEAD_OFFICE` |
| Internet banking / mobile banking | İnternet bankçılıq / mobil bankçılıq | `channel_type` |
| Contact centre | Çağrı mərkəzi | `CONTACT_CENTER` |
| Complaint | Şikayət | `interaction.is_complaint` |
| Economic region / district (rayon) | İqtisadi rayon / rayon | `admin_region.region_type` |
| Public holiday / transferred rest day | Bayram günü / köçürülmüş istirahət günü | `holiday_date.day_type` |

<!-- BEGIN TRACEABILITY -->
## Traceability

<!-- Generated by python -m generator docs. -->

| System | Conceptual | Logical | Physical | Dictionary | Lineage |
|---|---|---|---|---|---|
| `mdm_db` Reference / MDM | [conceptual model](../models/conceptual/conceptual_model.md) | [mdm.md](../models/logical/mdm.md) | [DDL](../models/physical/mdm_db/) · [DBML](../models/physical/mdm_db/mdm_db.dbml) · [ERD](../models/physical/mdm_db/erd.md) | [mdm_db.md](mdm_db.md) · [csv](mdm_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 209 MVM attributes sourced from `mdm_db` |
| `crm_db` CRM / KYC Onboarding | [conceptual model](../models/conceptual/conceptual_model.md) | [crm.md](../models/logical/crm.md) | [DDL](../models/physical/crm_db/) · [DBML](../models/physical/crm_db/crm_db.dbml) · [ERD](../models/physical/crm_db/erd.md) | [crm_db.md](crm_db.md) · [csv](crm_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 236 MVM attributes sourced from `crm_db` |
| `cbs_db` Core Banking (CIF + deposits) | [conceptual model](../models/conceptual/conceptual_model.md) | [cbs.md](../models/logical/cbs.md) | [DDL](../models/physical/cbs_db/) · [DBML](../models/physical/cbs_db/cbs_db.dbml) · [ERD](../models/physical/cbs_db/erd.md) | [cbs_db.md](cbs_db.md) · [csv](cbs_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 589 MVM attributes sourced from `cbs_db` |
| `pay_db` Payments & Cards | [conceptual model](../models/conceptual/conceptual_model.md) | [pay.md](../models/logical/pay.md) | [DDL](../models/physical/pay_db/) · [DBML](../models/physical/pay_db/pay_db.dbml) · [ERD](../models/physical/pay_db/erd.md) | [pay_db.md](pay_db.md) · [csv](pay_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 445 MVM attributes sourced from `pay_db` |
| `los_db` Loan Origination & Servicing | [conceptual model](../models/conceptual/conceptual_model.md) | [los.md](../models/logical/los.md) | [DDL](../models/physical/los_db/) · [DBML](../models/physical/los_db/los_db.dbml) · [ERD](../models/physical/los_db/erd.md) | [los_db.md](los_db.md) · [csv](los_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 438 MVM attributes sourced from `los_db` |
| `chn_db` Digital & Branch Channels | [conceptual model](../models/conceptual/conceptual_model.md) | [chn.md](../models/logical/chn.md) | [DDL](../models/physical/chn_db/) · [DBML](../models/physical/chn_db/chn_db.dbml) · [ERD](../models/physical/chn_db/erd.md) | [chn_db.md](chn_db.md) · [csv](chn_db.csv) | [mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv) — 149 MVM attributes sourced from `chn_db` |

Lineage rules and coverage: [mapping/README.md](../mapping/README.md) · deliberate deviations from the MVM: [overrides/README.md](../overrides/README.md) · MVM source description: [source/mvm_model.md](../source/mvm_model.md)
<!-- END TRACEABILITY -->
