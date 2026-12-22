-- los_db : tables
-- Standard audit / soft-delete columns are appended by 03_standard_columns_triggers.sql.
-- Cross-system references (no FK, business key only):
--   cif_no, account_no, transaction_ref -> cbs_db ; onboarding_case_no, consent_ref -> crm_db
--   payment_order_ref                   -> pay_db ; branch_code / employee_code / channel_code -> chn_db
--   currency_code, product_type_code, benchmark_code, region_code -> mdm_db

/* =====================================================================================
   PRODUCTS & ORIGINATION
   ===================================================================================== */
CREATE TABLE core.loan_product (
    loan_product_id      bigint GENERATED ALWAYS AS IDENTITY,
    loan_product_code    varchar(20)   NOT NULL,
    product_type_code    varchar(30)   NOT NULL,
    product_name         varchar(150)  NOT NULL,
    loan_purpose         varchar(30)   NOT NULL,
    customer_type_scope  varchar(20)   NOT NULL,
    currency_code        char(3)       NOT NULL DEFAULT 'AZN',
    min_amount           numeric(19,4) NOT NULL,
    max_amount           numeric(19,4) NOT NULL,
    min_term_months      smallint      NOT NULL,
    max_term_months      smallint      NOT NULL,
    rate_type            varchar(10)   NOT NULL DEFAULT 'FIXED',
    benchmark_code       varchar(30),
    min_rate             numeric(9,6)  NOT NULL,
    max_rate             numeric(9,6)  NOT NULL,
    repayment_method     varchar(20)   NOT NULL DEFAULT 'ANNUITY',
    day_count_convention varchar(10)   NOT NULL DEFAULT 'ACT_365',
    collateral_required  boolean       NOT NULL DEFAULT false,
    max_ltv_percent      numeric(5,2),
    origination_fee_percent numeric(9,6),
    state_programme_code varchar(20),
    is_revolving         boolean       NOT NULL DEFAULT false,
    product_status       varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    launched_on          date,
    withdrawn_on         date,
    CONSTRAINT pk_loan_product PRIMARY KEY (loan_product_id),
    CONSTRAINT uq_loan_product_code UNIQUE (loan_product_code),
    CONSTRAINT fk_loan_product__purpose FOREIGN KEY (loan_purpose) REFERENCES core.lkp_loan_purpose (code),
    CONSTRAINT ck_loan_product_scope   CHECK (customer_type_scope IN ('INDIVIDUAL', 'BUSINESS', 'ALL')),
    CONSTRAINT ck_loan_product_amounts CHECK (max_amount >= min_amount AND min_amount > 0),
    CONSTRAINT ck_loan_product_terms   CHECK (max_term_months >= min_term_months AND min_term_months > 0),
    CONSTRAINT ck_loan_product_rates   CHECK (max_rate >= min_rate AND min_rate >= 0),
    CONSTRAINT ck_loan_product_rtype   CHECK (rate_type IN ('FIXED', 'VARIABLE')),
    CONSTRAINT ck_loan_product_method  CHECK (repayment_method IN ('ANNUITY', 'EQUAL_PRINCIPAL', 'BULLET', 'BALLOON', 'INTEREST_ONLY', 'REVOLVING')),
    CONSTRAINT ck_loan_product_dcc     CHECK (day_count_convention IN ('ACT_365', 'ACT_360', 'ACT_ACT', 'D30_360')),
    CONSTRAINT ck_loan_product_status  CHECK (product_status IN ('DRAFT', 'ACTIVE', 'SUSPENDED', 'WITHDRAWN'))
);
COMMENT ON TABLE  core.loan_product IS 'Operational loan product parameters. product_type_code -> mdm_db.product_type. Feeds MVM reference.product_type and loan.pricing (product defaults).';
COMMENT ON COLUMN core.loan_product.state_programme_code IS 'State support programme the product belongs to, if any (e.g. mortgage / credit-guarantee fund programmes).';

CREATE TABLE core.credit_application (
    credit_application_id    bigint GENERATED ALWAYS AS IDENTITY,
    application_no           varchar(20)   NOT NULL,
    application_type         varchar(20)   NOT NULL DEFAULT 'NEW',
    cif_no                   varchar(10),
    onboarding_case_no       varchar(20),
    loan_product_id          bigint        NOT NULL,
    loan_purpose             varchar(30)   NOT NULL,
    purpose_description      varchar(500),
    requested_amount         numeric(19,4) NOT NULL,
    requested_currency_code  char(3)       NOT NULL,
    requested_term_months    smallint      NOT NULL,
    monthly_income_amount    numeric(19,4),
    monthly_obligations_amount numeric(19,4),
    dti_percent              numeric(6,2),
    application_status       varchar(30)   NOT NULL DEFAULT 'DRAFT',
    status_reason            varchar(300),
    channel_code             varchar(20)   NOT NULL,
    branch_code              varchar(10),
    credit_officer_employee_code varchar(20),
    submitted_at             timestamptz,
    decided_at               timestamptz,
    offer_valid_until        date,
    existing_loan_account_no varchar(20),
    CONSTRAINT pk_credit_application PRIMARY KEY (credit_application_id),
    CONSTRAINT uq_credit_application_no UNIQUE (application_no),
    CONSTRAINT fk_credit_application__product FOREIGN KEY (loan_product_id)    REFERENCES core.loan_product (loan_product_id),
    CONSTRAINT fk_credit_application__purpose FOREIGN KEY (loan_purpose)       REFERENCES core.lkp_loan_purpose (code),
    CONSTRAINT fk_credit_application__status  FOREIGN KEY (application_status) REFERENCES core.lkp_application_status (code),
    CONSTRAINT ck_credit_application_type   CHECK (application_type IN ('NEW', 'TOP_UP', 'REFINANCE', 'LIMIT_INCREASE', 'RENEWAL')),
    CONSTRAINT ck_credit_application_party  CHECK (cif_no IS NOT NULL OR onboarding_case_no IS NOT NULL),
    CONSTRAINT ck_credit_application_cif    CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_credit_application_amount CHECK (requested_amount > 0 AND requested_term_months > 0),
    CONSTRAINT ck_credit_application_topup  CHECK (application_type = 'NEW' OR existing_loan_account_no IS NOT NULL OR application_type = 'RENEWAL')
);
COMMENT ON TABLE  core.credit_application IS 'Loan / credit-line application from submission to decision and contracting. Cross-system key = application_no. Feeds MVM loan.credit_application.';
COMMENT ON COLUMN core.credit_application.dti_percent IS 'Debt-to-income ratio computed at underwriting (CBAR responsible-lending requirements).';

CREATE TABLE core.credit_application_status_history (
    credit_application_status_history_id bigint GENERATED ALWAYS AS IDENTITY,
    credit_application_id bigint       NOT NULL,
    previous_status       varchar(30),
    new_status            varchar(30)  NOT NULL,
    changed_at            timestamptz  NOT NULL DEFAULT now(),
    changed_by            varchar(100),
    change_reason         varchar(300),
    CONSTRAINT pk_credit_application_status_history PRIMARY KEY (credit_application_status_history_id),
    CONSTRAINT fk_credit_application_status_history__app FOREIGN KEY (credit_application_id) REFERENCES core.credit_application (credit_application_id)
);
COMMENT ON TABLE core.credit_application_status_history IS 'Trigger-maintained history of application status (pipeline / time-to-decision analytics).';

CREATE TABLE core.application_party (
    application_party_id   bigint GENERATED ALWAYS AS IDENTITY,
    credit_application_id  bigint        NOT NULL,
    party_role             varchar(20)   NOT NULL,
    cif_no                 varchar(10),
    party_name             varchar(300)  NOT NULL,
    fin                    char(7),
    voen                   char(10),
    monthly_income_amount  numeric(19,4),
    employer_name          varchar(200),
    liability_share_percent numeric(5,2),
    CONSTRAINT pk_application_party PRIMARY KEY (application_party_id),
    CONSTRAINT fk_application_party__app  FOREIGN KEY (credit_application_id) REFERENCES core.credit_application (credit_application_id),
    CONSTRAINT fk_application_party__role FOREIGN KEY (party_role)            REFERENCES core.lkp_party_role (code),
    CONSTRAINT ck_application_party_cif   CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_application_party_fin   CHECK (fin ~ '^[0-9A-Z]{7}$'),
    CONSTRAINT ck_application_party_voen  CHECK (voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_application_party_id    CHECK (cif_no IS NOT NULL OR fin IS NOT NULL OR voen IS NOT NULL),
    CONSTRAINT ck_application_party_share CHECK (liability_share_percent IS NULL OR liability_share_percent BETWEEN 0 AND 100)
);
COMMENT ON TABLE core.application_party IS 'Borrowers, co-borrowers, guarantors and pledgors of an application (customers or not yet customers). Feeds MVM customer.party_relationship (borrower / guarantor roles).';

CREATE TABLE core.credit_bureau_inquiry (
    credit_bureau_inquiry_id bigint GENERATED ALWAYS AS IDENTITY,
    inquiry_ref              varchar(30)   NOT NULL,
    credit_application_id    bigint        NOT NULL,
    application_party_id     bigint        NOT NULL,
    bureau_code              varchar(20)   NOT NULL,
    subject_fin              char(7),
    subject_voen             char(10),
    consent_ref              varchar(30),
    requested_at             timestamptz   NOT NULL DEFAULT now(),
    responded_at             timestamptz,
    response_status          varchar(20)   NOT NULL DEFAULT 'PENDING',
    credit_score             smallint,
    score_band               varchar(10),
    active_loans_count       smallint,
    total_outstanding_azn    numeric(19,4),
    total_monthly_payment_azn numeric(19,4),
    max_dpd_last_12m         smallint,
    has_written_off_loans    boolean,
    report_uri               varchar(500),
    CONSTRAINT pk_credit_bureau_inquiry PRIMARY KEY (credit_bureau_inquiry_id),
    CONSTRAINT uq_credit_bureau_inquiry_ref UNIQUE (inquiry_ref),
    CONSTRAINT fk_credit_bureau_inquiry__app   FOREIGN KEY (credit_application_id) REFERENCES core.credit_application (credit_application_id),
    CONSTRAINT fk_credit_bureau_inquiry__party FOREIGN KEY (application_party_id)  REFERENCES core.application_party (application_party_id),
    CONSTRAINT ck_credit_bureau_inquiry_bureau  CHECK (bureau_code IN ('AKB', 'CBAR_CCR')),
    CONSTRAINT ck_credit_bureau_inquiry_subject CHECK (subject_fin IS NOT NULL OR subject_voen IS NOT NULL),
    CONSTRAINT ck_credit_bureau_inquiry_status  CHECK (response_status IN ('PENDING', 'SUCCESS', 'NO_HIT', 'ERROR'))
);
COMMENT ON TABLE  core.credit_bureau_inquiry IS 'Credit-history inquiries: AKB = Azerbaijan Credit Bureau (private bureau), CBAR_CCR = Central Credit Registry of CBAR. Requires the subject''s consent (crm_db.consent). Feeds MVM loan.credit_application.credit_score.';

CREATE TABLE core.credit_decision (
    credit_decision_id     bigint GENERATED ALWAYS AS IDENTITY,
    credit_application_id  bigint        NOT NULL,
    decision_seq           smallint      NOT NULL,
    decision_level         varchar(30)   NOT NULL,
    decision               varchar(30)   NOT NULL,
    internal_score         smallint,
    internal_rating        varchar(10),
    approved_amount        numeric(19,4),
    approved_currency_code char(3),
    approved_term_months   smallint,
    approved_rate          numeric(9,6),
    conditions_text        varchar(2000),
    decline_reason_code    varchar(30),
    decided_by             varchar(100)  NOT NULL,
    decided_at             timestamptz   NOT NULL DEFAULT now(),
    committee_minutes_ref  varchar(50),
    CONSTRAINT pk_credit_decision PRIMARY KEY (credit_decision_id),
    CONSTRAINT uq_credit_decision UNIQUE (credit_application_id, decision_seq),
    CONSTRAINT fk_credit_decision__app FOREIGN KEY (credit_application_id) REFERENCES core.credit_application (credit_application_id),
    CONSTRAINT ck_credit_decision_level    CHECK (decision_level IN ('AUTO_SCORECARD', 'CREDIT_OFFICER', 'BRANCH_COMMITTEE', 'HEAD_OFFICE_COMMITTEE', 'MANAGEMENT_BOARD', 'SUPERVISORY_BOARD')),
    CONSTRAINT ck_credit_decision_decision CHECK (decision IN ('APPROVED', 'CONDITIONALLY_APPROVED', 'DECLINED', 'REFERRED')),
    CONSTRAINT ck_credit_decision_approved CHECK (decision NOT IN ('APPROVED', 'CONDITIONALLY_APPROVED') OR (approved_amount > 0 AND approved_term_months > 0 AND approved_rate IS NOT NULL)),
    CONSTRAINT ck_credit_decision_declined CHECK (decision <> 'DECLINED' OR decline_reason_code IS NOT NULL)
);
COMMENT ON TABLE core.credit_decision IS 'Decisions on an application at each authority level (scorecard, officer, committees). Feeds MVM loan.credit_application (underwriting_decision, approved_*) and loan.credit_review.';

/* =====================================================================================
   FACILITIES & LOAN ACCOUNTS
   ===================================================================================== */
CREATE TABLE core.facility (
    facility_id           bigint GENERATED ALWAYS AS IDENTITY,
    facility_no           varchar(20)   NOT NULL,
    cif_no                varchar(10)   NOT NULL,
    credit_application_id bigint,
    facility_type         varchar(30)   NOT NULL,
    currency_code         char(3)       NOT NULL,
    committed_amount      numeric(19,4) NOT NULL,
    is_revolving          boolean       NOT NULL DEFAULT false,
    available_from        date          NOT NULL,
    availability_end_date date,
    maturity_date         date          NOT NULL,
    review_date           date,
    branch_code           varchar(10)   NOT NULL,
    facility_status       varchar(20)   NOT NULL DEFAULT 'APPROVED',
    CONSTRAINT pk_facility PRIMARY KEY (facility_id),
    CONSTRAINT uq_facility_no UNIQUE (facility_no),
    CONSTRAINT fk_facility__app FOREIGN KEY (credit_application_id) REFERENCES core.credit_application (credit_application_id),
    CONSTRAINT ck_facility_cif    CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_facility_type   CHECK (facility_type IN ('TERM_LOAN', 'REVOLVING_CREDIT_LINE', 'NON_REVOLVING_CREDIT_LINE', 'CREDIT_CARD_LIMIT', 'OVERDRAFT')),
    CONSTRAINT ck_facility_amount CHECK (committed_amount > 0),
    CONSTRAINT ck_facility_dates  CHECK (maturity_date > available_from),
    CONSTRAINT ck_facility_status CHECK (facility_status IN ('APPROVED', 'ACTIVE', 'SUSPENDED', 'MATURED', 'CANCELLED', 'CLOSED'))
);
COMMENT ON TABLE core.facility IS 'Approved credit commitment (limit) under which one or more loan accounts / drawdowns are booked; also the approved limit of overdrafts and credit cards. Cross-system key = facility_no. Feeds MVM loan.facility.';

CREATE TABLE core.loan_account (
    loan_account_id          bigint GENERATED ALWAYS AS IDENTITY,
    loan_account_no          varchar(20)   NOT NULL,
    contract_no              varchar(30)   NOT NULL,
    contract_date            date          NOT NULL,
    facility_id              bigint,
    credit_application_id    bigint,
    loan_product_id          bigint        NOT NULL,
    cif_no                   varchar(10)   NOT NULL,
    currency_code            char(3)       NOT NULL,
    principal_amount         numeric(19,4) NOT NULL,
    disbursed_amount         numeric(19,4) NOT NULL DEFAULT 0,
    outstanding_principal    numeric(19,4) NOT NULL DEFAULT 0,
    outstanding_interest     numeric(19,4) NOT NULL DEFAULT 0,
    outstanding_penalty      numeric(19,4) NOT NULL DEFAULT 0,
    rate_type                varchar(10)   NOT NULL,
    interest_rate            numeric(9,6)  NOT NULL,
    benchmark_code           varchar(30),
    spread_bps               integer,
    effective_annual_rate    numeric(9,6),
    penalty_rate             numeric(9,6),
    day_count_convention     varchar(10)   NOT NULL DEFAULT 'ACT_365',
    repayment_method         varchar(20)   NOT NULL,
    repayment_frequency      varchar(20)   NOT NULL DEFAULT 'MONTHLY',
    term_months              smallint      NOT NULL,
    payment_day              smallint,
    first_payment_date       date,
    maturity_date            date          NOT NULL,
    settlement_account_no    varchar(20)   NOT NULL,
    loan_status              varchar(30)   NOT NULL DEFAULT 'PENDING_DISBURSEMENT',
    status_reason            varchar(300),
    days_past_due            integer       NOT NULL DEFAULT 0,
    asset_classification     varchar(20)   NOT NULL DEFAULT 'STANDARD',
    ifrs9_stage              smallint      NOT NULL DEFAULT 1,
    is_restructured          boolean       NOT NULL DEFAULT false,
    branch_code              varchar(10)   NOT NULL,
    credit_officer_employee_code varchar(20),
    closed_on                date,
    CONSTRAINT pk_loan_account PRIMARY KEY (loan_account_id),
    CONSTRAINT uq_loan_account_no UNIQUE (loan_account_no),
    CONSTRAINT uq_loan_account_contract UNIQUE (contract_no),
    CONSTRAINT fk_loan_account__facility FOREIGN KEY (facility_id)           REFERENCES core.facility (facility_id),
    CONSTRAINT fk_loan_account__app      FOREIGN KEY (credit_application_id) REFERENCES core.credit_application (credit_application_id),
    CONSTRAINT fk_loan_account__product  FOREIGN KEY (loan_product_id)       REFERENCES core.loan_product (loan_product_id),
    CONSTRAINT fk_loan_account__status   FOREIGN KEY (loan_status)           REFERENCES core.lkp_loan_status (code),
    CONSTRAINT fk_loan_account__class    FOREIGN KEY (asset_classification)  REFERENCES core.lkp_asset_classification (code),
    CONSTRAINT ck_loan_account_cif       CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_loan_account_amounts   CHECK (principal_amount > 0 AND disbursed_amount BETWEEN 0 AND principal_amount AND outstanding_principal >= 0 AND outstanding_interest >= 0 AND outstanding_penalty >= 0),
    CONSTRAINT ck_loan_account_rtype     CHECK (rate_type IN ('FIXED', 'VARIABLE')),
    CONSTRAINT ck_loan_account_var       CHECK (rate_type = 'FIXED' OR benchmark_code IS NOT NULL),
    CONSTRAINT ck_loan_account_dcc       CHECK (day_count_convention IN ('ACT_365', 'ACT_360', 'ACT_ACT', 'D30_360')),
    CONSTRAINT ck_loan_account_method    CHECK (repayment_method IN ('ANNUITY', 'EQUAL_PRINCIPAL', 'BULLET', 'BALLOON', 'INTEREST_ONLY', 'REVOLVING')),
    CONSTRAINT ck_loan_account_frequency CHECK (repayment_frequency IN ('WEEKLY', 'MONTHLY', 'QUARTERLY', 'SEMI_ANNUAL', 'ANNUAL', 'AT_MATURITY')),
    CONSTRAINT ck_loan_account_payday    CHECK (payment_day IS NULL OR payment_day BETWEEN 1 AND 31),
    CONSTRAINT ck_loan_account_dpd       CHECK (days_past_due >= 0),
    CONSTRAINT ck_loan_account_stage     CHECK (ifrs9_stage BETWEEN 1 AND 3),
    CONSTRAINT ck_loan_account_dates     CHECK (maturity_date > contract_date)
);
COMMENT ON TABLE  core.loan_account IS 'Booked loan (contract) with current balances, pricing, delinquency and classification. Cross-system key = loan_account_no. Feeds MVM loan.loan_account (and drawdown for facility utilisations).';
COMMENT ON COLUMN core.loan_account.effective_annual_rate IS 'Real annual interest rate including fees, disclosed to the borrower (faktiki illik faiz dərəcəsi).';
COMMENT ON COLUMN core.loan_account.asset_classification  IS 'CBAR asset-quality category (standard / watch / substandard / doubtful / loss).';
COMMENT ON COLUMN core.loan_account.settlement_account_no IS 'CBS account used for disbursement and repayment debits (-> cbs_db.account.account_no).';

CREATE TABLE core.loan_status_history (
    loan_status_history_id bigint GENERATED ALWAYS AS IDENTITY,
    loan_account_id bigint       NOT NULL,
    previous_status varchar(30),
    new_status      varchar(30)  NOT NULL,
    changed_at      timestamptz  NOT NULL DEFAULT now(),
    changed_by      varchar(100),
    change_reason   varchar(300),
    CONSTRAINT pk_loan_status_history PRIMARY KEY (loan_status_history_id),
    CONSTRAINT fk_loan_status_history__loan FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id)
);
COMMENT ON TABLE core.loan_status_history IS 'Trigger-maintained history of loan_status changes (NPL entry / cure, write-off, closure).';

CREATE TABLE core.loan_rate_history (
    loan_rate_history_id bigint GENERATED ALWAYS AS IDENTITY,
    loan_account_id      bigint        NOT NULL,
    effective_from       date          NOT NULL,
    effective_to         date,
    interest_rate        numeric(9,6)  NOT NULL,
    benchmark_rate       numeric(9,6),
    spread_bps           integer,
    change_reason        varchar(20)   NOT NULL,
    CONSTRAINT pk_loan_rate_history PRIMARY KEY (loan_rate_history_id),
    CONSTRAINT uq_loan_rate_history UNIQUE (loan_account_id, effective_from),
    CONSTRAINT fk_loan_rate_history__loan FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT ck_loan_rate_history_reason CHECK (change_reason IN ('ORIGINATION', 'REPRICING', 'MODIFICATION', 'PROMOTION_END', 'PENALTY')),
    CONSTRAINT ck_loan_rate_history_dates  CHECK (effective_to IS NULL OR effective_to > effective_from)
);
COMMENT ON TABLE core.loan_rate_history IS 'Effective-dated interest rate of a loan (origination, floating resets, modifications). Feeds MVM loan.pricing.';

/* =====================================================================================
   DISBURSEMENT, SCHEDULE, REPAYMENT
   ===================================================================================== */
CREATE TABLE core.disbursement (
    disbursement_id      bigint GENERATED ALWAYS AS IDENTITY,
    disbursement_ref     varchar(30)   NOT NULL,
    loan_account_id      bigint        NOT NULL,
    sequence_no          smallint      NOT NULL DEFAULT 1,
    amount               numeric(19,4) NOT NULL,
    currency_code        char(3)       NOT NULL,
    fee_amount           numeric(19,4) NOT NULL DEFAULT 0,
    disbursement_method  varchar(30)   NOT NULL,
    destination_iban     varchar(34),
    destination_name     varchar(300),
    destination_bank_code varchar(11),
    value_date           date          NOT NULL,
    executed_at          timestamptz,
    disbursement_status  varchar(20)   NOT NULL DEFAULT 'PENDING',
    cbs_transaction_ref  varchar(35),
    payment_order_ref    varchar(35),
    reversal_reason      varchar(300),
    CONSTRAINT pk_disbursement PRIMARY KEY (disbursement_id),
    CONSTRAINT uq_disbursement_ref UNIQUE (disbursement_ref),
    CONSTRAINT uq_disbursement_seq UNIQUE (loan_account_id, sequence_no),
    CONSTRAINT fk_disbursement__loan FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT ck_disbursement_amount CHECK (amount > 0 AND fee_amount >= 0),
    CONSTRAINT ck_disbursement_method CHECK (disbursement_method IN ('TO_OWN_ACCOUNT', 'TO_THIRD_PARTY_ACCOUNT', 'TO_MERCHANT', 'CASH', 'TO_CARD')),
    CONSTRAINT ck_disbursement_status CHECK (disbursement_status IN ('PENDING', 'EXECUTED', 'FAILED', 'REVERSED')),
    CONSTRAINT ck_disbursement_dest   CHECK (disbursement_method IN ('TO_OWN_ACCOUNT', 'CASH', 'TO_CARD') OR destination_iban IS NOT NULL)
);
COMMENT ON TABLE core.disbursement IS 'Release of loan funds (single or tranches) to the borrower''s account, a seller / merchant or in cash. Feeds MVM loan.disbursement and loan.drawdown.';

CREATE TABLE core.repayment_schedule (
    repayment_schedule_id bigint GENERATED ALWAYS AS IDENTITY,
    loan_account_id       bigint        NOT NULL,
    schedule_version      smallint      NOT NULL DEFAULT 1,
    installment_no        smallint      NOT NULL,
    due_date              date          NOT NULL,
    opening_principal     numeric(19,4) NOT NULL,
    principal_due         numeric(19,4) NOT NULL,
    interest_due          numeric(19,4) NOT NULL,
    fee_due               numeric(19,4) NOT NULL DEFAULT 0,
    total_due             numeric(19,4) GENERATED ALWAYS AS (principal_due + interest_due + fee_due) STORED,
    closing_principal     numeric(19,4) NOT NULL,
    principal_paid        numeric(19,4) NOT NULL DEFAULT 0,
    interest_paid         numeric(19,4) NOT NULL DEFAULT 0,
    fee_paid              numeric(19,4) NOT NULL DEFAULT 0,
    penalty_paid          numeric(19,4) NOT NULL DEFAULT 0,
    fully_paid_on         date,
    installment_status    varchar(20)   NOT NULL DEFAULT 'SCHEDULED',
    is_current_version    boolean       NOT NULL DEFAULT true,
    CONSTRAINT pk_repayment_schedule PRIMARY KEY (repayment_schedule_id),
    CONSTRAINT uq_repayment_schedule UNIQUE (loan_account_id, schedule_version, installment_no),
    CONSTRAINT fk_repayment_schedule__loan FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT ck_repayment_schedule_amounts CHECK (principal_due >= 0 AND interest_due >= 0 AND fee_due >= 0 AND principal_paid >= 0 AND interest_paid >= 0),
    CONSTRAINT ck_repayment_schedule_status  CHECK (installment_status IN ('SCHEDULED', 'DUE', 'PARTIALLY_PAID', 'PAID', 'OVERDUE', 'WAIVED', 'SUPERSEDED'))
);
COMMENT ON TABLE core.repayment_schedule IS 'Instalment plan of a loan with paid amounts per instalment. A restructuring creates a new schedule_version; old rows become SUPERSEDED / is_current_version = false. Feeds MVM loan.amortization_schedule.';

CREATE TABLE core.repayment (
    repayment_id        bigint GENERATED ALWAYS AS IDENTITY,
    repayment_ref       varchar(30)   NOT NULL,
    loan_account_id     bigint        NOT NULL,
    received_at         timestamptz   NOT NULL DEFAULT now(),
    value_date          date          NOT NULL,
    amount              numeric(19,4) NOT NULL,
    currency_code       char(3)       NOT NULL,
    principal_component numeric(19,4) NOT NULL DEFAULT 0,
    interest_component  numeric(19,4) NOT NULL DEFAULT 0,
    penalty_component   numeric(19,4) NOT NULL DEFAULT 0,
    fee_component       numeric(19,4) NOT NULL DEFAULT 0,
    repayment_type      varchar(20)   NOT NULL,
    repayment_source    varchar(20)   NOT NULL,
    source_account_no   varchar(20),
    cbs_transaction_ref varchar(35),
    payment_order_ref   varchar(35),
    repayment_status    varchar(20)   NOT NULL DEFAULT 'RECEIVED',
    reversal_reason     varchar(300),
    CONSTRAINT pk_repayment PRIMARY KEY (repayment_id),
    CONSTRAINT uq_repayment_ref UNIQUE (repayment_ref),
    CONSTRAINT fk_repayment__loan FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT ck_repayment_amount CHECK (amount > 0),
    CONSTRAINT ck_repayment_split  CHECK (repayment_status <> 'ALLOCATED' OR principal_component + interest_component + penalty_component + fee_component = amount),
    CONSTRAINT ck_repayment_type   CHECK (repayment_type IN ('SCHEDULED', 'OVERDUE', 'PARTIAL_PREPAYMENT', 'FULL_PREPAYMENT', 'RECOVERY')),
    CONSTRAINT ck_repayment_source CHECK (repayment_source IN ('AUTO_DEBIT', 'CASH', 'TRANSFER', 'CARD', 'TERMINAL', 'COLLATERAL_SALE', 'GUARANTEE_CALL')),
    CONSTRAINT ck_repayment_status CHECK (repayment_status IN ('RECEIVED', 'ALLOCATED', 'REVERSED'))
);
COMMENT ON TABLE  core.repayment IS 'Money received against a loan and its split into principal / interest / penalty / fees. Feeds MVM loan.repayment.';
COMMENT ON COLUMN core.repayment.repayment_source IS 'TERMINAL = cash-in payment terminals / kiosks common in Azerbaijan.';

CREATE TABLE core.repayment_allocation (
    repayment_allocation_id bigint GENERATED ALWAYS AS IDENTITY,
    repayment_id            bigint        NOT NULL,
    repayment_schedule_id   bigint        NOT NULL,
    principal_amount        numeric(19,4) NOT NULL DEFAULT 0,
    interest_amount         numeric(19,4) NOT NULL DEFAULT 0,
    penalty_amount          numeric(19,4) NOT NULL DEFAULT 0,
    fee_amount              numeric(19,4) NOT NULL DEFAULT 0,
    CONSTRAINT pk_repayment_allocation PRIMARY KEY (repayment_allocation_id),
    CONSTRAINT uq_repayment_allocation UNIQUE (repayment_id, repayment_schedule_id),
    CONSTRAINT fk_repayment_allocation__repayment FOREIGN KEY (repayment_id)          REFERENCES core.repayment (repayment_id),
    CONSTRAINT fk_repayment_allocation__schedule  FOREIGN KEY (repayment_schedule_id) REFERENCES core.repayment_schedule (repayment_schedule_id),
    CONSTRAINT ck_repayment_allocation_amounts CHECK (principal_amount >= 0 AND interest_amount >= 0 AND penalty_amount >= 0 AND fee_amount >= 0)
);
COMMENT ON TABLE core.repayment_allocation IS 'Resolves the many-to-many between repayments and instalments (one payment can settle several instalments and vice versa).';

/* =====================================================================================
   COLLATERAL, GUARANTEES, COVENANTS
   ===================================================================================== */
CREATE TABLE core.collateral (
    collateral_id          bigint GENERATED ALWAYS AS IDENTITY,
    collateral_ref         varchar(30)   NOT NULL,
    collateral_type        varchar(30)   NOT NULL,
    owner_cif_no           varchar(10),
    owner_name             varchar(300)  NOT NULL,
    owner_fin_or_voen      varchar(10),
    description            varchar(1000) NOT NULL,
    region_code            varchar(10),
    address_line           varchar(300),
    registry_type          varchar(30)   NOT NULL DEFAULT 'NONE',
    registry_number        varchar(50),
    registered_on          date,
    current_market_value   numeric(19,4),
    currency_code          char(3)       NOT NULL DEFAULT 'AZN',
    last_valuation_date    date,
    insurance_policy_no    varchar(50),
    insurer_name           varchar(200),
    insurance_expiry_date  date,
    collateral_status      varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_collateral PRIMARY KEY (collateral_id),
    CONSTRAINT uq_collateral_ref UNIQUE (collateral_ref),
    CONSTRAINT fk_collateral__type FOREIGN KEY (collateral_type) REFERENCES core.lkp_collateral_type (code),
    CONSTRAINT ck_collateral_cif      CHECK (owner_cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_collateral_owner_id CHECK (owner_fin_or_voen ~ '^([0-9]{10}|[0-9A-Z]{7})$'),
    CONSTRAINT ck_collateral_registry CHECK (registry_type IN ('REAL_ESTATE_REGISTRY', 'MOVABLE_PROPERTY_REGISTRY', 'VEHICLE_REGISTRY', 'NONE')),
    CONSTRAINT ck_collateral_status   CHECK (collateral_status IN ('PENDING_REGISTRATION', 'ACTIVE', 'RELEASED', 'REPOSSESSED', 'SOLD'))
);
COMMENT ON TABLE  core.collateral IS 'Assets pledged to the bank (mortgage on real estate, pledge of vehicles, deposits, gold, goods). Feeds MVM loan.collateral_link (collateral master itself belongs to the out-of-scope MVM collateral domain).';
COMMENT ON COLUMN core.collateral.registry_type IS 'Where the encumbrance is registered: state real-estate registry, movable-property pledge registry, vehicle registry.';

CREATE TABLE core.collateral_valuation (
    collateral_valuation_id bigint GENERATED ALWAYS AS IDENTITY,
    collateral_id           bigint        NOT NULL,
    valuation_date          date          NOT NULL,
    valuation_type          varchar(20)   NOT NULL,
    market_value            numeric(19,4) NOT NULL,
    forced_sale_value       numeric(19,4),
    currency_code           char(3)       NOT NULL,
    valuer_name             varchar(200),
    valuer_license_no       varchar(50),
    report_ref              varchar(50),
    next_valuation_due      date,
    CONSTRAINT pk_collateral_valuation PRIMARY KEY (collateral_valuation_id),
    CONSTRAINT uq_collateral_valuation UNIQUE (collateral_id, valuation_date, valuation_type),
    CONSTRAINT fk_collateral_valuation__collateral FOREIGN KEY (collateral_id) REFERENCES core.collateral (collateral_id),
    CONSTRAINT ck_collateral_valuation_type   CHECK (valuation_type IN ('INITIAL', 'PERIODIC', 'EVENT_DRIVEN', 'INDEXATION')),
    CONSTRAINT ck_collateral_valuation_values CHECK (market_value >= 0 AND (forced_sale_value IS NULL OR forced_sale_value >= 0))
);
COMMENT ON TABLE core.collateral_valuation IS 'Appraisals of a collateral by licensed valuers. Feeds MVM loan.collateral_link valuation attributes.';

CREATE TABLE core.loan_collateral_link (
    loan_collateral_link_id bigint GENERATED ALWAYS AS IDENTITY,
    collateral_id           bigint        NOT NULL,
    loan_account_id         bigint,
    facility_id             bigint,
    lien_rank               smallint      NOT NULL DEFAULT 1,
    pledged_amount          numeric(19,4) NOT NULL,
    currency_code           char(3)       NOT NULL,
    haircut_percent         numeric(5,2),
    ltv_at_origination      numeric(6,2),
    pledge_contract_no      varchar(30),
    linked_on               date          NOT NULL,
    released_on             date,
    link_status             varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_loan_collateral_link PRIMARY KEY (loan_collateral_link_id),
    CONSTRAINT fk_loan_collateral_link__collateral FOREIGN KEY (collateral_id)   REFERENCES core.collateral (collateral_id),
    CONSTRAINT fk_loan_collateral_link__loan       FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT fk_loan_collateral_link__facility   FOREIGN KEY (facility_id)     REFERENCES core.facility (facility_id),
    CONSTRAINT ck_loan_collateral_link_target CHECK (loan_account_id IS NOT NULL OR facility_id IS NOT NULL),
    CONSTRAINT ck_loan_collateral_link_rank   CHECK (lien_rank >= 1),
    CONSTRAINT ck_loan_collateral_link_amount CHECK (pledged_amount > 0),
    CONSTRAINT ck_loan_collateral_link_hc     CHECK (haircut_percent IS NULL OR haircut_percent BETWEEN 0 AND 100),
    CONSTRAINT ck_loan_collateral_link_status CHECK (link_status IN ('ACTIVE', 'RELEASED', 'SUBSTITUTED', 'ENFORCED'))
);
COMMENT ON TABLE core.loan_collateral_link IS 'Pledge of a collateral to a loan or facility (many-to-many, with lien rank and pledged amount). Feeds MVM loan.collateral_link.';

CREATE TABLE core.guarantee (
    guarantee_id       bigint GENERATED ALWAYS AS IDENTITY,
    guarantee_ref      varchar(30)   NOT NULL,
    loan_account_id    bigint,
    facility_id        bigint,
    guarantor_type     varchar(20)   NOT NULL,
    guarantor_cif_no   varchar(10),
    guarantor_name     varchar(300)  NOT NULL,
    guarantor_fin_or_voen varchar(10),
    guaranteed_amount  numeric(19,4) NOT NULL,
    coverage_percent   numeric(5,2),
    currency_code      char(3)       NOT NULL,
    contract_no        varchar(30),
    issued_on          date          NOT NULL,
    expiry_date        date,
    called_on          date,
    called_amount      numeric(19,4),
    guarantee_status   varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_guarantee PRIMARY KEY (guarantee_id),
    CONSTRAINT uq_guarantee_ref UNIQUE (guarantee_ref),
    CONSTRAINT fk_guarantee__loan     FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT fk_guarantee__facility FOREIGN KEY (facility_id)     REFERENCES core.facility (facility_id),
    CONSTRAINT ck_guarantee_target  CHECK (loan_account_id IS NOT NULL OR facility_id IS NOT NULL),
    CONSTRAINT ck_guarantee_type    CHECK (guarantor_type IN ('INDIVIDUAL', 'LEGAL_ENTITY', 'STATE_GUARANTEE_FUND', 'BANK', 'INSURER')),
    CONSTRAINT ck_guarantee_cif     CHECK (guarantor_cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_guarantee_id      CHECK (guarantor_fin_or_voen ~ '^([0-9]{10}|[0-9A-Z]{7})$'),
    CONSTRAINT ck_guarantee_amount  CHECK (guaranteed_amount > 0),
    CONSTRAINT ck_guarantee_pct     CHECK (coverage_percent IS NULL OR coverage_percent BETWEEN 0 AND 100),
    CONSTRAINT ck_guarantee_status  CHECK (guarantee_status IN ('ACTIVE', 'CALLED', 'RELEASED', 'EXPIRED'))
);
COMMENT ON TABLE core.guarantee IS 'Personal, corporate or state-fund guarantees (suretyship) received for a loan or facility. Feeds MVM loan.guarantee.';

CREATE TABLE core.covenant (
    covenant_id         bigint GENERATED ALWAYS AS IDENTITY,
    covenant_ref        varchar(30)   NOT NULL,
    facility_id         bigint,
    loan_account_id     bigint,
    covenant_type       varchar(20)   NOT NULL,
    description         varchar(1000) NOT NULL,
    metric_code         varchar(30),
    threshold_operator  varchar(2),
    threshold_value     numeric(19,4),
    test_frequency      varchar(20),
    next_test_date      date,
    last_test_date      date,
    last_test_result    varchar(20),
    covenant_status     varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_covenant PRIMARY KEY (covenant_id),
    CONSTRAINT uq_covenant_ref UNIQUE (covenant_ref),
    CONSTRAINT fk_covenant__facility FOREIGN KEY (facility_id)     REFERENCES core.facility (facility_id),
    CONSTRAINT fk_covenant__loan     FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT ck_covenant_target CHECK (facility_id IS NOT NULL OR loan_account_id IS NOT NULL),
    CONSTRAINT ck_covenant_type   CHECK (covenant_type IN ('FINANCIAL', 'REPORTING', 'AFFIRMATIVE', 'NEGATIVE')),
    CONSTRAINT ck_covenant_op     CHECK (threshold_operator IN ('<', '<=', '>', '>=', '=')),
    CONSTRAINT ck_covenant_freq   CHECK (test_frequency IN ('MONTHLY', 'QUARTERLY', 'SEMI_ANNUAL', 'ANNUAL', 'ON_EVENT')),
    CONSTRAINT ck_covenant_result CHECK (last_test_result IN ('MET', 'BREACHED', 'WAIVED', 'NOT_TESTED')),
    CONSTRAINT ck_covenant_status CHECK (covenant_status IN ('ACTIVE', 'WAIVED', 'BREACHED', 'TERMINATED'))
);
COMMENT ON TABLE core.covenant IS 'Contractual covenants (mainly SME / business loans) and their latest test result. Feeds MVM loan.covenant.';

/* =====================================================================================
   PERIODIC CREDIT REVIEW
   ===================================================================================== */
CREATE TABLE core.credit_review (
    credit_review_id                bigint GENERATED ALWAYS AS IDENTITY,
    review_ref                      varchar(30)   NOT NULL,
    cif_no                          varchar(10)   NOT NULL,
    facility_id                     bigint,
    loan_account_id                 bigint,
    review_type                     varchar(20)   NOT NULL,
    review_date                     date          NOT NULL,
    review_status                   varchar(20)   NOT NULL DEFAULT 'DRAFT',
    financial_statement_date        date,
    financial_performance_assessment varchar(20),
    covenant_compliance_summary     varchar(20),
    collateral_revaluation_required boolean       NOT NULL DEFAULT false,
    previous_internal_rating        varchar(10),
    new_internal_rating             varchar(10),
    previous_asset_classification   varchar(20),
    new_asset_classification        varchar(20),
    previous_ifrs9_stage            smallint,
    new_ifrs9_stage                 smallint,
    recommended_action              varchar(20),
    committee_level                 varchar(30),
    committee_date                  date,
    committee_decision              varchar(30),
    committee_minutes_ref           varchar(50),
    reviewer_employee_code          varchar(20),
    approved_by                     varchar(100),
    next_review_due_date            date,
    review_comments                 varchar(4000),
    CONSTRAINT pk_credit_review PRIMARY KEY (credit_review_id),
    CONSTRAINT uq_credit_review_ref UNIQUE (review_ref),
    CONSTRAINT fk_credit_review__facility  FOREIGN KEY (facility_id)                   REFERENCES core.facility (facility_id),
    CONSTRAINT fk_credit_review__loan      FOREIGN KEY (loan_account_id)               REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT fk_credit_review__prev_cls  FOREIGN KEY (previous_asset_classification) REFERENCES core.lkp_asset_classification (code),
    CONSTRAINT fk_credit_review__new_cls   FOREIGN KEY (new_asset_classification)      REFERENCES core.lkp_asset_classification (code),
    CONSTRAINT ck_credit_review_cif        CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_credit_review_target     CHECK (facility_id IS NOT NULL OR loan_account_id IS NOT NULL),
    CONSTRAINT ck_credit_review_type       CHECK (review_type IN ('ANNUAL', 'INTERIM', 'TRIGGERED', 'RENEWAL', 'WATCHLIST')),
    CONSTRAINT ck_credit_review_status     CHECK (review_status IN ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'APPROVED', 'REJECTED', 'DEFERRED')),
    CONSTRAINT ck_credit_review_fin_perf   CHECK (financial_performance_assessment IN ('STRONG', 'SATISFACTORY', 'ADEQUATE', 'WEAK', 'POOR')),
    CONSTRAINT ck_credit_review_covenants  CHECK (covenant_compliance_summary IN ('COMPLIANT', 'MINOR_BREACH', 'MATERIAL_BREACH', 'WAIVED', 'NOT_APPLICABLE')),
    CONSTRAINT ck_credit_review_stages     CHECK ((previous_ifrs9_stage IS NULL OR previous_ifrs9_stage BETWEEN 1 AND 3) AND (new_ifrs9_stage IS NULL OR new_ifrs9_stage BETWEEN 1 AND 3)),
    CONSTRAINT ck_credit_review_action     CHECK (recommended_action IN ('MAINTAIN', 'UPGRADE', 'DOWNGRADE', 'WATCHLIST', 'RESTRUCTURE', 'EXIT')),
    CONSTRAINT ck_credit_review_committee  CHECK (committee_level IN ('CREDIT_OFFICER', 'BRANCH_COMMITTEE', 'HEAD_OFFICE_COMMITTEE', 'MANAGEMENT_BOARD', 'SUPERVISORY_BOARD')),
    CONSTRAINT ck_credit_review_decision   CHECK (committee_decision IN ('APPROVED', 'APPROVED_WITH_CONDITIONS', 'REJECTED', 'DEFERRED', 'REFERRED')),
    CONSTRAINT ck_credit_review_dates      CHECK (next_review_due_date IS NULL OR next_review_due_date > review_date)
);
COMMENT ON TABLE  core.credit_review IS 'Periodic (annual / interim) and event-triggered credit reviews of existing facilities and loans - mainly SME / business borrowers and watch-listed exposures; records rating, classification and stage before / after and the committee decision. Feeds MVM loan.credit_review.';
COMMENT ON COLUMN core.credit_review.financial_statement_date IS 'Date of the borrower financial statements analysed in the review.';
COMMENT ON COLUMN core.credit_review.new_asset_classification IS 'CBAR asset-quality category proposed / approved by the review.';

/* =====================================================================================
   SERVICING EVENTS: MODIFICATION, DELINQUENCY, PROVISION, WRITE-OFF
   ===================================================================================== */
CREATE TABLE core.loan_modification (
    loan_modification_id  bigint GENERATED ALWAYS AS IDENTITY,
    modification_ref      varchar(30)   NOT NULL,
    loan_account_id       bigint        NOT NULL,
    modification_type     varchar(30)   NOT NULL,
    reason                varchar(500)  NOT NULL,
    is_forbearance        boolean       NOT NULL DEFAULT false,
    requested_on          date          NOT NULL,
    approved_on           date,
    approved_by           varchar(100),
    effective_date        date,
    old_interest_rate     numeric(9,6),
    new_interest_rate     numeric(9,6),
    old_maturity_date     date,
    new_maturity_date     date,
    old_outstanding_principal numeric(19,4),
    new_outstanding_principal numeric(19,4),
    deferral_months       smallint,
    new_schedule_version  smallint,
    modification_status   varchar(20)   NOT NULL DEFAULT 'REQUESTED',
    CONSTRAINT pk_loan_modification PRIMARY KEY (loan_modification_id),
    CONSTRAINT uq_loan_modification_ref UNIQUE (modification_ref),
    CONSTRAINT fk_loan_modification__loan FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT ck_loan_modification_type   CHECK (modification_type IN ('TERM_EXTENSION', 'RATE_CHANGE', 'PAYMENT_HOLIDAY', 'PRINCIPAL_REDUCTION', 'RESTRUCTURING', 'CURRENCY_CONVERSION', 'CAPITALISATION')),
    CONSTRAINT ck_loan_modification_status CHECK (modification_status IN ('REQUESTED', 'APPROVED', 'REJECTED', 'EXECUTED', 'CANCELLED'))
);
COMMENT ON TABLE core.loan_modification IS 'Changes to loan terms (extension, rate change, payment holiday, restructuring, FX-to-AZN conversion). Feeds MVM loan.modification.';

CREATE TABLE core.delinquency_snapshot (
    delinquency_snapshot_id bigint GENERATED ALWAYS AS IDENTITY,
    loan_account_id         bigint        NOT NULL,
    snapshot_date           date          NOT NULL,
    days_past_due           integer       NOT NULL,
    dpd_bucket              varchar(20)   NOT NULL,
    overdue_principal       numeric(19,4) NOT NULL DEFAULT 0,
    overdue_interest        numeric(19,4) NOT NULL DEFAULT 0,
    overdue_penalty         numeric(19,4) NOT NULL DEFAULT 0,
    outstanding_principal   numeric(19,4) NOT NULL,
    asset_classification    varchar(20)   NOT NULL,
    ifrs9_stage             smallint      NOT NULL,
    CONSTRAINT pk_delinquency_snapshot PRIMARY KEY (delinquency_snapshot_id),
    CONSTRAINT uq_delinquency_snapshot UNIQUE (loan_account_id, snapshot_date),
    CONSTRAINT fk_delinquency_snapshot__loan  FOREIGN KEY (loan_account_id)      REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT fk_delinquency_snapshot__class FOREIGN KEY (asset_classification) REFERENCES core.lkp_asset_classification (code),
    CONSTRAINT ck_delinquency_snapshot_dpd    CHECK (days_past_due >= 0),
    CONSTRAINT ck_delinquency_snapshot_bucket CHECK (dpd_bucket IN ('CURRENT', 'DPD_1_30', 'DPD_31_60', 'DPD_61_90', 'DPD_91_180', 'DPD_181_360', 'DPD_360_PLUS')),
    CONSTRAINT ck_delinquency_snapshot_stage  CHECK (ifrs9_stage BETWEEN 1 AND 3)
);
COMMENT ON TABLE core.delinquency_snapshot IS 'End-of-day delinquency position per loan (written by the EOD batch, only for non-closed loans). Feeds MVM loan.loan_account delinquency attributes.';

CREATE TABLE core.loan_provision (
    loan_provision_id     bigint GENERATED ALWAYS AS IDENTITY,
    loan_account_id       bigint        NOT NULL,
    reporting_date        date          NOT NULL,
    provision_basis       varchar(20)   NOT NULL,
    ifrs9_stage           smallint,
    asset_classification  varchar(20),
    exposure_amount       numeric(19,4) NOT NULL,
    provision_rate_percent numeric(9,6),
    provision_amount      numeric(19,4) NOT NULL,
    currency_code         char(3)       NOT NULL,
    provision_amount_azn  numeric(19,4) NOT NULL,
    movement_amount_azn   numeric(19,4),
    calculation_source    varchar(20)   NOT NULL,
    calculated_at         timestamptz   NOT NULL DEFAULT now(),
    CONSTRAINT pk_loan_provision PRIMARY KEY (loan_provision_id),
    CONSTRAINT uq_loan_provision UNIQUE (loan_account_id, reporting_date, provision_basis),
    CONSTRAINT fk_loan_provision__loan  FOREIGN KEY (loan_account_id)      REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT fk_loan_provision__class FOREIGN KEY (asset_classification) REFERENCES core.lkp_asset_classification (code),
    CONSTRAINT ck_loan_provision_basis  CHECK (provision_basis IN ('IFRS9_ECL', 'CBAR_REGULATORY')),
    CONSTRAINT ck_loan_provision_stage  CHECK (ifrs9_stage IS NULL OR ifrs9_stage BETWEEN 1 AND 3),
    CONSTRAINT ck_loan_provision_rule   CHECK ((provision_basis = 'IFRS9_ECL' AND ifrs9_stage IS NOT NULL) OR (provision_basis = 'CBAR_REGULATORY' AND asset_classification IS NOT NULL)),
    CONSTRAINT ck_loan_provision_amount CHECK (provision_amount >= 0 AND exposure_amount >= 0),
    CONSTRAINT ck_loan_provision_source CHECK (calculation_source IN ('LOS_RULES', 'RISK_ENGINE_IMPORT', 'MANUAL'))
);
COMMENT ON TABLE core.loan_provision IS 'Month-end loan-loss provisions under both bases: IFRS 9 ECL (usually imported from the risk engine) and CBAR regulatory provisioning by asset classification. Feeds MVM loan.loan_ecl_provision.';

CREATE TABLE core.write_off (
    write_off_id          bigint GENERATED ALWAYS AS IDENTITY,
    write_off_ref         varchar(30)   NOT NULL,
    loan_account_id       bigint        NOT NULL,
    write_off_date        date          NOT NULL,
    write_off_type        varchar(10)   NOT NULL,
    principal_amount      numeric(19,4) NOT NULL DEFAULT 0,
    interest_amount       numeric(19,4) NOT NULL DEFAULT 0,
    penalty_amount        numeric(19,4) NOT NULL DEFAULT 0,
    total_amount          numeric(19,4) GENERATED ALWAYS AS (principal_amount + interest_amount + penalty_amount) STORED,
    currency_code         char(3)       NOT NULL,
    days_past_due_at_write_off integer,
    reason_code           varchar(30)   NOT NULL,
    approval_reference    varchar(50),
    approved_by           varchar(100),
    recovered_to_date     numeric(19,4) NOT NULL DEFAULT 0,
    recovery_status       varchar(20)   NOT NULL DEFAULT 'ACTIVE_PURSUIT',
    write_off_status      varchar(20)   NOT NULL DEFAULT 'PENDING_APPROVAL',
    CONSTRAINT pk_write_off PRIMARY KEY (write_off_id),
    CONSTRAINT uq_write_off_ref UNIQUE (write_off_ref),
    CONSTRAINT fk_write_off__loan FOREIGN KEY (loan_account_id) REFERENCES core.loan_account (loan_account_id),
    CONSTRAINT ck_write_off_type     CHECK (write_off_type IN ('FULL', 'PARTIAL')),
    CONSTRAINT ck_write_off_amounts  CHECK (principal_amount >= 0 AND interest_amount >= 0 AND penalty_amount >= 0 AND recovered_to_date >= 0),
    CONSTRAINT ck_write_off_reason   CHECK (reason_code IN ('UNCOLLECTABLE', 'BORROWER_DECEASED', 'BANKRUPTCY', 'FRAUD', 'STATUTE_OF_LIMITATIONS', 'COURT_DECISION', 'DEBT_SALE', 'OTHER')),
    CONSTRAINT ck_write_off_recovery CHECK (recovery_status IN ('ACTIVE_PURSUIT', 'LEGAL_ACTION', 'SUSPENDED', 'CLOSED_PARTIAL', 'CLOSED_FULL', 'CLOSED_NONE')),
    CONSTRAINT ck_write_off_status   CHECK (write_off_status IN ('PENDING_APPROVAL', 'APPROVED', 'POSTED', 'REVERSED'))
);
COMMENT ON TABLE core.write_off IS 'Write-off of uncollectable loan balances to off-balance accounts and subsequent recovery tracking. Feeds MVM loan.write_off.';
