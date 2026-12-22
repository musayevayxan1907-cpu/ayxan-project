-- cbs_db : tables
-- Standard audit / soft-delete columns are appended by 03_standard_columns_triggers.sql.
-- Cross-system references (no FK, business key only):
--   currency_code / country_code / region_code / product_type_code / benchmark_code -> mdm_db
--   branch_code / employee_code / channel_code                                     -> chn_db
--   onboarding_case_no                                                             -> crm_db
--   los_facility_no                                                                -> los_db

/* =====================================================================================
   CUSTOMER INFORMATION FILE (CIF)
   ===================================================================================== */
CREATE TABLE core.customer (
    customer_id                bigint GENERATED ALWAYS AS IDENTITY,
    cif_no                     varchar(10)  NOT NULL,
    customer_type              varchar(30)  NOT NULL,
    customer_status            varchar(30)  NOT NULL DEFAULT 'ACTIVE',
    status_reason              varchar(300),
    display_name               varchar(300) NOT NULL,
    is_resident                boolean      NOT NULL,
    residence_country_code     char(3)      NOT NULL DEFAULT 'AZE',
    tax_residence_country_code char(3),
    preferred_language         char(2)      NOT NULL DEFAULT 'AZ',
    home_branch_code           varchar(10)  NOT NULL,
    customer_since             date         NOT NULL DEFAULT current_date,
    closed_on                  date,
    closure_reason             varchar(300),
    merged_into_customer_id    bigint,
    onboarding_case_no         varchar(20),
    acquisition_channel_code   varchar(20),
    is_insider                 boolean      NOT NULL DEFAULT false,
    CONSTRAINT pk_customer PRIMARY KEY (customer_id),
    CONSTRAINT ck_customer_cif CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_customer_lang CHECK (preferred_language IN ('AZ', 'EN', 'RU')),
    CONSTRAINT ck_customer_closed CHECK ((customer_status IN ('CLOSED', 'MERGED', 'DECEASED')) OR closed_on IS NULL),
    CONSTRAINT fk_customer__type   FOREIGN KEY (customer_type)   REFERENCES core.lkp_customer_type (code),
    CONSTRAINT fk_customer__status FOREIGN KEY (customer_status) REFERENCES core.lkp_customer_status (code),
    CONSTRAINT fk_customer__merged FOREIGN KEY (merged_into_customer_id) REFERENCES core.customer (customer_id)
);
COMMENT ON TABLE  core.customer IS 'Golden customer record (CIF). One row per party with a relationship to the bank; subtype rows in individual_customer or corporate_customer. Cross-system key = cif_no. Feeds MVM customer.party.';
COMMENT ON COLUMN core.customer.cif_no             IS 'Customer Information File number - 10-digit bank-wide customer number used by all other systems.';
COMMENT ON COLUMN core.customer.is_resident        IS 'Currency-regulation residency (rezident / qeyri-rezident) per Azerbaijani currency legislation.';
COMMENT ON COLUMN core.customer.home_branch_code   IS 'Branch of record (-> chn_db.branch.branch_code).';
COMMENT ON COLUMN core.customer.onboarding_case_no IS 'Originating onboarding case (-> crm_db.onboarding_case.case_no).';
COMMENT ON COLUMN core.customer.is_insider         IS 'Person related to the bank (CBAR related-party rules).';

CREATE TABLE core.customer_status_history (
    customer_status_history_id bigint GENERATED ALWAYS AS IDENTITY,
    customer_id     bigint       NOT NULL,
    previous_status varchar(30),
    new_status      varchar(30)  NOT NULL,
    changed_at      timestamptz  NOT NULL DEFAULT now(),
    changed_by      varchar(100),
    change_reason   varchar(300),
    CONSTRAINT pk_customer_status_history PRIMARY KEY (customer_status_history_id),
    CONSTRAINT fk_customer_status_history__customer FOREIGN KEY (customer_id) REFERENCES core.customer (customer_id)
);
COMMENT ON TABLE core.customer_status_history IS 'Trigger-maintained history of customer_status changes. Feeds MVM customer.party lifecycle.';

CREATE TABLE core.individual_customer (
    customer_id               bigint       NOT NULL,
    fin                       char(7),
    voen                      char(10),
    last_name                 varchar(100) NOT NULL,
    first_name                varchar(100) NOT NULL,
    patronymic                varchar(100),
    last_name_latin           varchar(100),
    first_name_latin          varchar(100),
    gender                    char(1),
    date_of_birth             date         NOT NULL,
    place_of_birth            varchar(150),
    citizenship_country_code  char(3)      NOT NULL DEFAULT 'AZE',
    second_citizenship_country_code char(3),
    marital_status            varchar(20),
    number_of_dependents      smallint,
    education_level           varchar(20),
    employment_status         varchar(30),
    employer_name             varchar(200),
    employer_voen             char(10),
    occupation                varchar(150),
    monthly_income_amount     numeric(19,4),
    income_currency_code      char(3),
    date_of_death             date,
    CONSTRAINT pk_individual_customer PRIMARY KEY (customer_id),
    CONSTRAINT fk_individual_customer__customer FOREIGN KEY (customer_id) REFERENCES core.customer (customer_id),
    CONSTRAINT ck_individual_customer_fin  CHECK (fin ~ '^[0-9A-Z]{7}$'),
    CONSTRAINT ck_individual_customer_voen CHECK (voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_individual_customer_employer_voen CHECK (employer_voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_individual_customer_gender CHECK (gender IN ('M', 'F')),
    CONSTRAINT ck_individual_customer_marital CHECK (marital_status IN ('SINGLE', 'MARRIED', 'DIVORCED', 'WIDOWED')),
    CONSTRAINT ck_individual_customer_education CHECK (education_level IN ('SECONDARY', 'VOCATIONAL', 'BACHELOR', 'MASTER', 'DOCTORATE', 'OTHER')),
    CONSTRAINT ck_individual_customer_employment CHECK (employment_status IN ('EMPLOYED', 'SELF_EMPLOYED', 'UNEMPLOYED', 'RETIRED', 'STUDENT', 'MILITARY', 'OTHER')),
    CONSTRAINT ck_individual_customer_income CHECK (monthly_income_amount IS NULL OR monthly_income_amount >= 0),
    CONSTRAINT ck_individual_customer_dob CHECK (date_of_birth > DATE '1900-01-01')
);
COMMENT ON TABLE  core.individual_customer IS 'Natural-person subtype of customer (individuals and individual entrepreneurs). 1:1 with customer. Feeds MVM customer.individual_profile and customer.party.';
COMMENT ON COLUMN core.individual_customer.fin  IS 'FİN - 7-character personal identification number printed on the Azerbaijani ID card / residence permit. Natural key of a person in state registries.';
COMMENT ON COLUMN core.individual_customer.voen IS 'VÖEN - taxpayer number; mandatory for individual entrepreneurs (fərdi sahibkar).';
COMMENT ON COLUMN core.individual_customer.patronymic IS 'Father''s name (ata adı), part of the legal full name in Azerbaijan, e.g. "... oğlu / qızı".';
COMMENT ON COLUMN core.individual_customer.last_name_latin IS 'Latin transliteration as in the passport (for SWIFT / card embossing).';

CREATE TABLE core.corporate_customer (
    customer_id               bigint       NOT NULL,
    voen                      char(10)     NOT NULL,
    legal_name                varchar(300) NOT NULL,
    short_name                varchar(150),
    legal_name_latin          varchar(300),
    legal_form                varchar(30)  NOT NULL,
    state_registration_no     varchar(30),
    registration_date         date,
    registration_authority    varchar(200),
    registration_country_code char(3)      NOT NULL DEFAULT 'AZE',
    industry_classification_system varchar(20) NOT NULL DEFAULT 'IFNT',
    industry_code             varchar(10),
    employee_count            integer,
    annual_revenue_amount     numeric(19,4),
    revenue_currency_code     char(3),
    authorised_capital_amount numeric(19,4),
    lei_code                  char(20),
    is_publicly_listed        boolean      NOT NULL DEFAULT false,
    stock_exchange_code       varchar(10),
    is_sme                    boolean,
    CONSTRAINT pk_corporate_customer PRIMARY KEY (customer_id),
    CONSTRAINT fk_corporate_customer__customer FOREIGN KEY (customer_id) REFERENCES core.customer (customer_id),
    CONSTRAINT fk_corporate_customer__legal_form FOREIGN KEY (legal_form) REFERENCES core.lkp_legal_form (code),
    CONSTRAINT ck_corporate_customer_voen CHECK (voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_corporate_customer_lei  CHECK (lei_code ~ '^[A-Z0-9]{18}[0-9]{2}$'),
    CONSTRAINT ck_corporate_customer_employees CHECK (employee_count IS NULL OR employee_count >= 0)
);
COMMENT ON TABLE  core.corporate_customer IS 'Legal-entity subtype of customer (companies, state bodies, NGOs, branches of foreign entities). 1:1 with customer. Feeds MVM customer.corporate_profile and customer.party.';
COMMENT ON COLUMN core.corporate_customer.voen IS 'VÖEN - 10-digit taxpayer identification number issued by the State Tax Service; natural key of an entity.';
COMMENT ON COLUMN core.corporate_customer.industry_code IS 'Economic activity code (-> mdm_db.industry_code (classification_system, code_value)).';
COMMENT ON COLUMN core.corporate_customer.stock_exchange_code IS 'MIC / short code of the listing exchange (e.g. Baku Stock Exchange).';
COMMENT ON COLUMN core.corporate_customer.is_sme IS 'Micro / small / medium entrepreneurship status per national SME criteria.';

CREATE TABLE core.customer_address (
    customer_address_id bigint GENERATED ALWAYS AS IDENTITY,
    customer_id         bigint       NOT NULL,
    address_type        varchar(30)  NOT NULL,
    country_code        char(3)      NOT NULL DEFAULT 'AZE',
    region_code         varchar(10),
    city                varchar(100),
    address_line_1      varchar(200) NOT NULL,
    address_line_2      varchar(200),
    postal_code         varchar(10),
    latitude            numeric(9,6),
    longitude           numeric(9,6),
    is_primary          boolean      NOT NULL DEFAULT false,
    is_verified         boolean      NOT NULL DEFAULT false,
    verified_on         date,
    verification_method varchar(30),
    valid_from          date         NOT NULL DEFAULT current_date,
    valid_to            date,
    CONSTRAINT pk_customer_address PRIMARY KEY (customer_address_id),
    CONSTRAINT fk_customer_address__customer FOREIGN KEY (customer_id)  REFERENCES core.customer (customer_id),
    CONSTRAINT fk_customer_address__type     FOREIGN KEY (address_type) REFERENCES core.lkp_address_type (code),
    CONSTRAINT ck_customer_address_postal CHECK (country_code <> 'AZE' OR postal_code IS NULL OR postal_code ~ '^AZ[0-9]{4}$'),
    CONSTRAINT ck_customer_address_verif  CHECK (verification_method IN ('ID_DOCUMENT', 'UTILITY_BILL', 'E_GOV_REGISTRY', 'SITE_VISIT', 'SELF_DECLARED')),
    CONSTRAINT ck_customer_address_valid  CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE  core.customer_address IS 'Effective-dated customer addresses. Feeds MVM customer.party_address.';
COMMENT ON COLUMN core.customer_address.region_code IS 'City / rayon (-> mdm_db.admin_region.region_code).';

CREATE TABLE core.customer_contact (
    customer_contact_id bigint GENERATED ALWAYS AS IDENTITY,
    customer_id         bigint       NOT NULL,
    contact_type        varchar(30)  NOT NULL,
    contact_value       varchar(254) NOT NULL,
    contact_purpose     varchar(20)  NOT NULL DEFAULT 'PERSONAL',
    is_primary          boolean      NOT NULL DEFAULT false,
    is_verified         boolean      NOT NULL DEFAULT false,
    verified_at         timestamptz,
    verification_method varchar(20),
    do_not_contact      boolean      NOT NULL DEFAULT false,
    valid_from          date         NOT NULL DEFAULT current_date,
    valid_to            date,
    CONSTRAINT pk_customer_contact PRIMARY KEY (customer_contact_id),
    CONSTRAINT fk_customer_contact__customer FOREIGN KEY (customer_id)  REFERENCES core.customer (customer_id),
    CONSTRAINT fk_customer_contact__type     FOREIGN KEY (contact_type) REFERENCES core.lkp_contact_type (code),
    CONSTRAINT ck_customer_contact_phone CHECK (contact_type NOT IN ('MOBILE', 'LANDLINE', 'FAX') OR contact_value ~ '^\+[1-9][0-9]{6,14}$'),
    CONSTRAINT ck_customer_contact_email CHECK (contact_type <> 'EMAIL' OR contact_value ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'),
    CONSTRAINT ck_customer_contact_purpose CHECK (contact_purpose IN ('PERSONAL', 'BUSINESS', 'NOTIFICATION', 'EMERGENCY')),
    CONSTRAINT ck_customer_contact_verif   CHECK (verification_method IN ('SMS_OTP', 'EMAIL_LINK', 'CALL', 'IN_BRANCH')),
    CONSTRAINT ck_customer_contact_valid   CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE  core.customer_contact IS 'Phones, e-mails and other contact points of a customer. Feeds MVM customer.party_contact.';
COMMENT ON COLUMN core.customer_contact.contact_value IS 'Phones in E.164 (Azerbaijani mobile: +994 + 9 digits, e.g. +994501234567); e-mail as entered.';

CREATE TABLE core.customer_id_document (
    customer_id_document_id bigint GENERATED ALWAYS AS IDENTITY,
    customer_id             bigint       NOT NULL,
    document_type           varchar(30)  NOT NULL,
    document_series         varchar(10),
    document_number         varchar(30)  NOT NULL,
    issuing_country_code    char(3)      NOT NULL DEFAULT 'AZE',
    issuing_authority       varchar(200),
    issue_date              date,
    expiry_date             date,
    is_primary              boolean      NOT NULL DEFAULT false,
    is_verified             boolean      NOT NULL DEFAULT false,
    verified_on             date,
    verification_source     varchar(20),
    document_status         varchar(20)  NOT NULL DEFAULT 'VALID',
    crm_document_ref        varchar(30),
    CONSTRAINT pk_customer_id_document PRIMARY KEY (customer_id_document_id),
    CONSTRAINT fk_customer_id_document__customer FOREIGN KEY (customer_id)   REFERENCES core.customer (customer_id),
    CONSTRAINT fk_customer_id_document__type     FOREIGN KEY (document_type) REFERENCES core.lkp_id_document_type (code),
    CONSTRAINT ck_customer_id_document_dates  CHECK (expiry_date IS NULL OR issue_date IS NULL OR expiry_date > issue_date),
    CONSTRAINT ck_customer_id_document_source CHECK (verification_source IN ('PHYSICAL_DOCUMENT', 'E_GOV_REGISTRY', 'VIDEO_KYC', 'MANUAL')),
    CONSTRAINT ck_customer_id_document_status CHECK (document_status IN ('VALID', 'EXPIRED', 'REPLACED', 'LOST', 'INVALID'))
);
COMMENT ON TABLE  core.customer_id_document IS 'Identity and registration documents of the customer (ID card, passports, DYİ/MYİ permits, registration certificates). FIN / VÖEN themselves live on the subtype tables. Feeds MVM customer.party_identifier (and passport / national-id attributes of customer.party).';
COMMENT ON COLUMN core.customer_id_document.document_series IS 'Series prefix where applicable (e.g. AA / AZE on ID cards, C on passports).';
COMMENT ON COLUMN core.customer_id_document.crm_document_ref IS 'Scanned copy in the CRM/KYC document store (-> crm_db.party_document.document_ref).';

CREATE TABLE core.customer_relationship (
    customer_relationship_id bigint GENERATED ALWAYS AS IDENTITY,
    customer_id              bigint       NOT NULL,
    relationship_type        varchar(30)  NOT NULL,
    related_customer_id      bigint,
    related_party_name       varchar(300),
    related_party_fin        char(7),
    related_party_voen       char(10),
    related_party_country_code char(3),
    ownership_percent        numeric(5,2),
    is_controlling           boolean      NOT NULL DEFAULT false,
    authority_document_ref   varchar(100),
    valid_from               date         NOT NULL DEFAULT current_date,
    valid_to                 date,
    relationship_status      varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_customer_relationship PRIMARY KEY (customer_relationship_id),
    CONSTRAINT fk_customer_relationship__customer FOREIGN KEY (customer_id)         REFERENCES core.customer (customer_id),
    CONSTRAINT fk_customer_relationship__related  FOREIGN KEY (related_customer_id) REFERENCES core.customer (customer_id),
    CONSTRAINT fk_customer_relationship__type     FOREIGN KEY (relationship_type)   REFERENCES core.lkp_relationship_type (code),
    CONSTRAINT ck_customer_relationship_party  CHECK (related_customer_id IS NOT NULL OR related_party_name IS NOT NULL),
    CONSTRAINT ck_customer_relationship_self   CHECK (related_customer_id IS NULL OR related_customer_id <> customer_id),
    CONSTRAINT ck_customer_relationship_pct    CHECK (ownership_percent IS NULL OR ownership_percent BETWEEN 0 AND 100),
    CONSTRAINT ck_customer_relationship_fin    CHECK (related_party_fin ~ '^[0-9A-Z]{7}$'),
    CONSTRAINT ck_customer_relationship_voen   CHECK (related_party_voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_customer_relationship_status CHECK (relationship_status IN ('ACTIVE', 'INACTIVE', 'TERMINATED')),
    CONSTRAINT ck_customer_relationship_valid  CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE  core.customer_relationship IS 'Relationships of a customer to other parties - UBOs, founders, directors, signatories, guardians, group companies. The related party is either another CIF or a non-customer described inline. Feeds MVM customer.party_relationship and customer.relationship_hierarchy.';

/* =====================================================================================
   DEPOSIT PRODUCTS
   ===================================================================================== */
CREATE TABLE core.deposit_product (
    deposit_product_id        bigint GENERATED ALWAYS AS IDENTITY,
    product_code              varchar(20)  NOT NULL,
    product_type_code         varchar(30)  NOT NULL,
    product_name              varchar(150) NOT NULL,
    account_type              varchar(30)  NOT NULL,
    customer_type_scope       varchar(20)  NOT NULL DEFAULT 'ALL',
    min_term_days             integer,
    max_term_days             integer,
    early_withdrawal_allowed  boolean      NOT NULL DEFAULT true,
    top_up_allowed            boolean      NOT NULL DEFAULT true,
    auto_renewal_allowed      boolean      NOT NULL DEFAULT false,
    interest_capitalisation   boolean      NOT NULL DEFAULT false,
    interest_payment_frequency varchar(20),
    day_count_convention      varchar(10)  NOT NULL DEFAULT 'ACT_365',
    is_adif_insured           boolean      NOT NULL DEFAULT true,
    gl_code                   varchar(20),
    product_status            varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    launched_on               date,
    withdrawn_on              date,
    CONSTRAINT pk_deposit_product PRIMARY KEY (deposit_product_id),
    CONSTRAINT uq_deposit_product_code UNIQUE (product_code),
    CONSTRAINT fk_deposit_product__account_type FOREIGN KEY (account_type)               REFERENCES core.lkp_account_type (code),
    CONSTRAINT fk_deposit_product__frequency    FOREIGN KEY (interest_payment_frequency) REFERENCES core.lkp_frequency (code),
    CONSTRAINT ck_deposit_product_scope  CHECK (customer_type_scope IN ('INDIVIDUAL', 'BUSINESS', 'ALL')),
    CONSTRAINT ck_deposit_product_dcc    CHECK (day_count_convention IN ('ACT_365', 'ACT_360', 'ACT_ACT', 'D30_360')),
    CONSTRAINT ck_deposit_product_term   CHECK (max_term_days IS NULL OR min_term_days IS NULL OR max_term_days >= min_term_days),
    CONSTRAINT ck_deposit_product_status CHECK (product_status IN ('DRAFT', 'ACTIVE', 'SUSPENDED', 'WITHDRAWN'))
);
COMMENT ON TABLE  core.deposit_product IS 'Operational definition of deposit / current-account products (parameters used by the CBS). Feeds MVM reference.product_type (with mdm_db.product_type) and account.interest_rate.';
COMMENT ON COLUMN core.deposit_product.product_type_code IS '-> mdm_db.product_type.product_type_code';
COMMENT ON COLUMN core.deposit_product.is_adif_insured   IS 'Balances are protected by the Azerbaijan Deposit Insurance Fund (ADIF) within statutory limits.';
COMMENT ON COLUMN core.deposit_product.gl_code           IS 'Balance-sheet account of the CBAR chart of accounts to which balances are booked.';

CREATE TABLE core.product_interest_rate (
    product_interest_rate_id bigint GENERATED ALWAYS AS IDENTITY,
    deposit_product_id       bigint        NOT NULL,
    currency_code            char(3)       NOT NULL,
    term_from_days           integer       NOT NULL DEFAULT 0,
    term_to_days             integer,
    balance_from_amount      numeric(19,4) NOT NULL DEFAULT 0,
    balance_to_amount        numeric(19,4),
    rate_type                varchar(10)   NOT NULL DEFAULT 'FIXED',
    benchmark_code           varchar(30),
    spread_bps               integer,
    interest_rate            numeric(9,6)  NOT NULL,
    is_promotional           boolean       NOT NULL DEFAULT false,
    effective_from           date          NOT NULL,
    effective_to             date,
    approval_reference       varchar(50),
    CONSTRAINT pk_product_interest_rate PRIMARY KEY (product_interest_rate_id),
    CONSTRAINT fk_product_interest_rate__product FOREIGN KEY (deposit_product_id) REFERENCES core.deposit_product (deposit_product_id),
    CONSTRAINT ck_product_interest_rate_ccy   CHECK (currency_code ~ '^[A-Z]{3}$'),
    CONSTRAINT ck_product_interest_rate_type  CHECK (rate_type IN ('FIXED', 'VARIABLE')),
    CONSTRAINT ck_product_interest_rate_var   CHECK (rate_type = 'FIXED' OR benchmark_code IS NOT NULL),
    CONSTRAINT ck_product_interest_rate_value CHECK (interest_rate >= 0 AND interest_rate < 100),
    CONSTRAINT ck_product_interest_rate_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
);
COMMENT ON TABLE  core.product_interest_rate IS 'Interest-rate grid of a deposit product by currency, term band and balance tier, effective-dated (ALCO decisions). Feeds MVM account.interest_rate.';
COMMENT ON COLUMN core.product_interest_rate.interest_rate  IS 'Annual nominal rate in percent (e.g. 9.500000 = 9.5 %).';
COMMENT ON COLUMN core.product_interest_rate.benchmark_code IS '-> mdm_db.rate_benchmark.benchmark_code';

/* =====================================================================================
   ACCOUNTS
   ===================================================================================== */
CREATE TABLE core.account (
    account_id                bigint GENERATED ALWAYS AS IDENTITY,
    account_no                varchar(20)   NOT NULL,
    iban                      char(28)      NOT NULL,
    customer_id               bigint        NOT NULL,
    deposit_product_id        bigint        NOT NULL,
    account_type              varchar(30)   NOT NULL,
    currency_code             char(3)       NOT NULL,
    account_status            varchar(30)   NOT NULL DEFAULT 'PENDING_OPENING',
    status_reason             varchar(300),
    account_name              varchar(200),
    branch_code               varchar(10)   NOT NULL,
    opened_on                 date,
    closed_on                 date,
    closure_reason            varchar(300),
    term_days                 integer,
    maturity_date             date,
    auto_renewal              boolean       NOT NULL DEFAULT false,
    interest_rate             numeric(9,6),
    rate_type                 varchar(10),
    interest_payout_account_id bigint,
    is_adif_insured           boolean       NOT NULL DEFAULT true,
    last_customer_activity_on date,
    dormant_since             date,
    statement_frequency       varchar(20)   NOT NULL DEFAULT 'MONTHLY',
    statement_delivery        varchar(20)   NOT NULL DEFAULT 'INTERNET_BANKING',
    gl_code                   varchar(20),
    onboarding_case_no        varchar(20),
    opened_channel_code       varchar(20),
    CONSTRAINT pk_account PRIMARY KEY (account_id),
    CONSTRAINT fk_account__customer       FOREIGN KEY (customer_id)        REFERENCES core.customer (customer_id),
    CONSTRAINT fk_account__product        FOREIGN KEY (deposit_product_id) REFERENCES core.deposit_product (deposit_product_id),
    CONSTRAINT fk_account__type           FOREIGN KEY (account_type)       REFERENCES core.lkp_account_type (code),
    CONSTRAINT fk_account__status         FOREIGN KEY (account_status)     REFERENCES core.lkp_account_status (code),
    CONSTRAINT fk_account__payout_account FOREIGN KEY (interest_payout_account_id) REFERENCES core.account (account_id),
    CONSTRAINT fk_account__stmt_frequency FOREIGN KEY (statement_frequency) REFERENCES core.lkp_frequency (code),
    CONSTRAINT ck_account_iban     CHECK (iban ~ '^AZ[0-9]{2}[A-Z]{4}[A-Z0-9]{20}$'),
    CONSTRAINT ck_account_iban_no  CHECK (substr(iban, 9) = lpad(account_no, 20, '0')),
    CONSTRAINT ck_account_ccy      CHECK (currency_code ~ '^[A-Z]{3}$'),
    CONSTRAINT ck_account_rate     CHECK (interest_rate IS NULL OR (interest_rate >= 0 AND interest_rate < 100)),
    CONSTRAINT ck_account_rate_type CHECK (rate_type IN ('FIXED', 'VARIABLE')),
    CONSTRAINT ck_account_term     CHECK (account_type <> 'TERM_DEPOSIT' OR maturity_date IS NOT NULL),
    CONSTRAINT ck_account_closed   CHECK (account_status = 'CLOSED' OR closed_on IS NULL),
    CONSTRAINT ck_account_delivery CHECK (statement_delivery IN ('INTERNET_BANKING', 'EMAIL', 'PAPER', 'NONE'))
);
COMMENT ON TABLE  core.account IS 'Deposit, current, card and other customer accounts held in the CBS. Cross-system keys = account_no / iban. Feeds MVM account.deposit_account.';
COMMENT ON COLUMN core.account.account_no IS 'Internal account number = BBAN part of the IBAN (20 characters).';
COMMENT ON COLUMN core.account.iban       IS 'Azerbaijani IBAN: AZ + 2 check digits + 4-letter bank id + 20-character account number (28 characters).';
COMMENT ON COLUMN core.account.customer_id IS 'Primary owner; all holders incl. joint owners and signatories are in account_holder.';
COMMENT ON COLUMN core.account.is_adif_insured IS 'Account balance is covered by ADIF deposit insurance.';
COMMENT ON COLUMN core.account.gl_code    IS 'CBAR chart-of-accounts balance account used for this account.';
COMMENT ON COLUMN core.account.branch_code IS 'Branch of record (-> chn_db.branch.branch_code).';

CREATE TABLE core.account_status_history (
    account_status_history_id bigint GENERATED ALWAYS AS IDENTITY,
    account_id      bigint       NOT NULL,
    previous_status varchar(30),
    new_status      varchar(30)  NOT NULL,
    changed_at      timestamptz  NOT NULL DEFAULT now(),
    changed_by      varchar(100),
    change_reason   varchar(300),
    CONSTRAINT pk_account_status_history PRIMARY KEY (account_status_history_id),
    CONSTRAINT fk_account_status_history__account FOREIGN KEY (account_id) REFERENCES core.account (account_id)
);
COMMENT ON TABLE core.account_status_history IS 'Trigger-maintained history of account_status changes. Feeds MVM account.status_history.';

CREATE TABLE core.account_holder (
    account_holder_id     bigint GENERATED ALWAYS AS IDENTITY,
    account_id            bigint        NOT NULL,
    customer_id           bigint        NOT NULL,
    holder_role           varchar(30)   NOT NULL,
    ownership_percent     numeric(5,2),
    signing_authority     varchar(10)   NOT NULL DEFAULT 'FULL',
    signing_limit_amount  numeric(19,4),
    authority_document_ref varchar(100),
    valid_from            date          NOT NULL DEFAULT current_date,
    valid_to              date,
    holder_status         varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_account_holder PRIMARY KEY (account_holder_id),
    CONSTRAINT fk_account_holder__account  FOREIGN KEY (account_id)  REFERENCES core.account (account_id),
    CONSTRAINT fk_account_holder__customer FOREIGN KEY (customer_id) REFERENCES core.customer (customer_id),
    CONSTRAINT fk_account_holder__role     FOREIGN KEY (holder_role) REFERENCES core.lkp_holder_role (code),
    CONSTRAINT ck_account_holder_pct       CHECK (ownership_percent IS NULL OR ownership_percent BETWEEN 0 AND 100),
    CONSTRAINT ck_account_holder_authority CHECK (signing_authority IN ('FULL', 'LIMITED', 'JOINT', 'NONE')),
    CONSTRAINT ck_account_holder_status    CHECK (holder_status IN ('ACTIVE', 'SUSPENDED', 'TERMINATED')),
    CONSTRAINT ck_account_holder_valid     CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE  core.account_holder IS 'All parties with a role on an account (owners, joint owners, signatories, attorneys, guardians). Feeds MVM account.holder and customer.account_holder.';
COMMENT ON COLUMN core.account_holder.authority_document_ref IS 'Power of attorney / board decision / guardianship document reference.';

CREATE TABLE core.account_limit (
    account_limit_id     bigint GENERATED ALWAYS AS IDENTITY,
    account_id           bigint        NOT NULL,
    limit_type           varchar(30)   NOT NULL,
    limit_amount         numeric(19,4) NOT NULL,
    currency_code        char(3)       NOT NULL,
    reset_frequency      varchar(20),
    breach_action        varchar(20)   NOT NULL DEFAULT 'BLOCK',
    is_customer_requested boolean      NOT NULL DEFAULT false,
    valid_from           date          NOT NULL DEFAULT current_date,
    valid_to             date,
    limit_status         varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_account_limit PRIMARY KEY (account_limit_id),
    CONSTRAINT fk_account_limit__account   FOREIGN KEY (account_id)      REFERENCES core.account (account_id),
    CONSTRAINT fk_account_limit__type      FOREIGN KEY (limit_type)      REFERENCES core.lkp_limit_type (code),
    CONSTRAINT fk_account_limit__frequency FOREIGN KEY (reset_frequency) REFERENCES core.lkp_frequency (code),
    CONSTRAINT ck_account_limit_amount CHECK (limit_amount >= 0),
    CONSTRAINT ck_account_limit_action CHECK (breach_action IN ('BLOCK', 'WARN', 'ESCALATE')),
    CONSTRAINT ck_account_limit_status CHECK (limit_status IN ('ACTIVE', 'SUSPENDED', 'EXPIRED', 'CANCELLED')),
    CONSTRAINT ck_account_limit_valid  CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE core.account_limit IS 'Operational limits on an account (cash, transfer, card, balance caps). Feeds MVM account.account_limit.';

CREATE TABLE core.overdraft_facility (
    overdraft_facility_id bigint GENERATED ALWAYS AS IDENTITY,
    overdraft_ref         varchar(20)   NOT NULL,
    account_id            bigint        NOT NULL,
    los_facility_no       varchar(20),
    approved_limit_amount numeric(19,4) NOT NULL,
    currency_code         char(3)       NOT NULL,
    interest_rate         numeric(9,6)  NOT NULL,
    fee_amount            numeric(19,4),
    grace_period_days     smallint,
    approved_on           date          NOT NULL,
    effective_from        date          NOT NULL,
    expiry_date           date          NOT NULL,
    review_date           date,
    facility_status       varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    cancellation_reason   varchar(300),
    CONSTRAINT pk_overdraft_facility PRIMARY KEY (overdraft_facility_id),
    CONSTRAINT uq_overdraft_facility_ref UNIQUE (overdraft_ref),
    CONSTRAINT fk_overdraft_facility__account FOREIGN KEY (account_id) REFERENCES core.account (account_id),
    CONSTRAINT ck_overdraft_facility_limit  CHECK (approved_limit_amount > 0),
    CONSTRAINT ck_overdraft_facility_dates  CHECK (expiry_date > effective_from),
    CONSTRAINT ck_overdraft_facility_status CHECK (facility_status IN ('PENDING_ACTIVATION', 'ACTIVE', 'SUSPENDED', 'EXPIRED', 'CANCELLED'))
);
COMMENT ON TABLE  core.overdraft_facility IS 'Overdraft limit attached to a current / card account and serviced in the CBS. Feeds MVM account.overdraft_facility.';
COMMENT ON COLUMN core.overdraft_facility.los_facility_no IS 'Approved credit facility in the loan system (-> los_db.facility.facility_no).';

CREATE TABLE core.account_hold (
    account_hold_id      bigint GENERATED ALWAYS AS IDENTITY,
    account_id           bigint        NOT NULL,
    hold_type            varchar(30)   NOT NULL,
    hold_ref             varchar(50)   NOT NULL,
    amount               numeric(19,4),
    currency_code        char(3)       NOT NULL,
    is_full_block        boolean       NOT NULL DEFAULT false,
    placed_at            timestamptz   NOT NULL DEFAULT now(),
    expected_release_on  date,
    released_at          timestamptz,
    released_amount      numeric(19,4) NOT NULL DEFAULT 0,
    hold_status          varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    placing_authority    varchar(200),
    legal_document_no    varchar(50),
    legal_document_date  date,
    source_system        varchar(10)   NOT NULL DEFAULT 'CBS',
    source_reference     varchar(50),
    reason               varchar(500),
    CONSTRAINT pk_account_hold PRIMARY KEY (account_hold_id),
    CONSTRAINT uq_account_hold_ref UNIQUE (hold_ref),
    CONSTRAINT fk_account_hold__account FOREIGN KEY (account_id) REFERENCES core.account (account_id),
    CONSTRAINT fk_account_hold__type    FOREIGN KEY (hold_type)  REFERENCES core.lkp_hold_type (code),
    CONSTRAINT ck_account_hold_amount   CHECK (is_full_block OR amount > 0),
    CONSTRAINT ck_account_hold_released CHECK (released_amount >= 0 AND (amount IS NULL OR released_amount <= amount)),
    CONSTRAINT ck_account_hold_status   CHECK (hold_status IN ('ACTIVE', 'PARTIALLY_RELEASED', 'RELEASED', 'EXPIRED', 'CANCELLED')),
    CONSTRAINT ck_account_hold_source   CHECK (source_system IN ('CBS', 'PAY', 'LOS', 'CRM'))
);
COMMENT ON TABLE  core.account_hold IS 'Amount blocks and arrests on an account: card authorisations, pending payments, court / enforcement-officer arrests, tax-authority orders, AML holds, pledged deposits. Feeds MVM account.hold.';
COMMENT ON COLUMN core.account_hold.is_full_block IS 'True when all debit operations are blocked (arrest on the whole account) rather than a fixed amount.';
COMMENT ON COLUMN core.account_hold.placing_authority IS 'Court, enforcement officer (icra məmuru), State Tax Service, etc.';

CREATE TABLE core.account_balance (
    account_balance_id   bigint GENERATED ALWAYS AS IDENTITY,
    account_id           bigint        NOT NULL,
    balance_date         date          NOT NULL,
    currency_code        char(3)       NOT NULL,
    ledger_balance       numeric(19,4) NOT NULL,
    available_balance    numeric(19,4) NOT NULL,
    blocked_amount       numeric(19,4) NOT NULL DEFAULT 0,
    overdraft_used_amount numeric(19,4) NOT NULL DEFAULT 0,
    accrued_interest     numeric(19,4) NOT NULL DEFAULT 0,
    ledger_balance_azn   numeric(19,4) NOT NULL,
    cbar_rate            numeric(19,8) NOT NULL DEFAULT 1,
    CONSTRAINT pk_account_balance PRIMARY KEY (account_balance_id),
    CONSTRAINT uq_account_balance UNIQUE (account_id, balance_date),
    CONSTRAINT fk_account_balance__account FOREIGN KEY (account_id) REFERENCES core.account (account_id),
    CONSTRAINT ck_account_balance_rate CHECK (cbar_rate > 0)
);
COMMENT ON TABLE  core.account_balance IS 'End-of-day balance snapshot per account (written by the EOD batch). Feeds MVM account.balance.';
COMMENT ON COLUMN core.account_balance.ledger_balance_azn IS 'Ledger balance revalued to AZN at the CBAR official rate of balance_date.';

CREATE TABLE core.account_transaction (
    account_transaction_id bigint GENERATED ALWAYS AS IDENTITY,
    booking_date           date          NOT NULL,
    transaction_ref        varchar(35)   NOT NULL,
    account_id             bigint        NOT NULL,
    transaction_type       varchar(30)   NOT NULL,
    debit_credit           char(1)       NOT NULL,
    amount                 numeric(19,4) NOT NULL,
    currency_code          char(3)       NOT NULL,
    amount_azn             numeric(19,4) NOT NULL,
    exchange_rate          numeric(19,8),
    value_date             date          NOT NULL,
    posted_at              timestamptz   NOT NULL DEFAULT now(),
    balance_after          numeric(19,4),
    narrative              varchar(500),
    counterparty_name      varchar(300),
    counterparty_iban      varchar(34),
    counterparty_bank_code varchar(11),
    counterparty_tax_id    varchar(10),
    channel_code           varchar(20),
    branch_code            varchar(10),
    teller_employee_code   varchar(20),
    source_system          varchar(10)   NOT NULL DEFAULT 'CBS',
    source_reference       varchar(50),
    standing_order_id      bigint,
    account_fee_ref        varchar(35),
    is_reversal            boolean       NOT NULL DEFAULT false,
    reversed_transaction_ref varchar(35),
    gl_code                varchar(20),
    transaction_status     varchar(20)   NOT NULL DEFAULT 'POSTED',
    CONSTRAINT pk_account_transaction PRIMARY KEY (account_transaction_id, booking_date),
    CONSTRAINT uq_account_transaction_ref UNIQUE (transaction_ref, booking_date),
    CONSTRAINT fk_account_transaction__account FOREIGN KEY (account_id)       REFERENCES core.account (account_id),
    CONSTRAINT fk_account_transaction__type    FOREIGN KEY (transaction_type) REFERENCES core.lkp_transaction_type (code),
    CONSTRAINT ck_account_transaction_dc     CHECK (debit_credit IN ('D', 'C')),
    CONSTRAINT ck_account_transaction_amount CHECK (amount > 0 AND amount_azn >= 0),
    CONSTRAINT ck_account_transaction_source CHECK (source_system IN ('CBS', 'PAY', 'CARD', 'LOS', 'CHN')),
    CONSTRAINT ck_account_transaction_status CHECK (transaction_status IN ('PENDING', 'POSTED', 'REVERSED', 'FAILED')),
    CONSTRAINT ck_account_transaction_rev    CHECK (NOT is_reversal OR reversed_transaction_ref IS NOT NULL)
) PARTITION BY RANGE (booking_date);
COMMENT ON TABLE  core.account_transaction IS 'Posted account entries (one row per account leg). Monthly range-partitioned by booking_date; append-only - corrections are new REVERSAL rows. Feeds MVM account.account_transaction.';
COMMENT ON COLUMN core.account_transaction.source_system    IS 'System that originated the posting: PAY (payment_order_ref), CARD (card transaction id), LOS (disbursement / repayment ref), CHN (ATM transaction), CBS (internal).';
COMMENT ON COLUMN core.account_transaction.source_reference IS 'Business key of the originating record in source_system.';
COMMENT ON COLUMN core.account_transaction.counterparty_tax_id IS 'VÖEN (10 digits) or FİN (7 characters) of the counterparty, as carried in AZ payment orders.';

CALL core.ensure_monthly_partitions('core.account_transaction', DATE '2026-01-01', 24);

CREATE TABLE core.interest_accrual (
    interest_accrual_id    bigint GENERATED ALWAYS AS IDENTITY,
    account_id             bigint        NOT NULL,
    accrual_date           date          NOT NULL,
    principal_balance      numeric(19,4) NOT NULL,
    interest_rate          numeric(9,6)  NOT NULL,
    day_count_convention   varchar(10)   NOT NULL,
    accrued_amount         numeric(19,4) NOT NULL,
    cumulative_accrued     numeric(19,4) NOT NULL,
    withholding_tax_rate   numeric(9,6)  NOT NULL DEFAULT 0,
    withholding_tax_amount numeric(19,4) NOT NULL DEFAULT 0,
    accrual_status         varchar(20)   NOT NULL DEFAULT 'CALCULATED',
    posted_transaction_ref varchar(35),
    CONSTRAINT pk_interest_accrual PRIMARY KEY (interest_accrual_id),
    CONSTRAINT uq_interest_accrual UNIQUE (account_id, accrual_date),
    CONSTRAINT fk_interest_accrual__account FOREIGN KEY (account_id) REFERENCES core.account (account_id),
    CONSTRAINT ck_interest_accrual_dcc    CHECK (day_count_convention IN ('ACT_365', 'ACT_360', 'ACT_ACT', 'D30_360')),
    CONSTRAINT ck_interest_accrual_status CHECK (accrual_status IN ('CALCULATED', 'POSTED', 'REVERSED'))
);
COMMENT ON TABLE core.interest_accrual IS 'Daily interest accrual per interest-bearing account, incl. withholding tax where applicable. Feeds MVM account.interest_accrual.';

CREATE TABLE core.fee_schedule (
    fee_schedule_id    bigint GENERATED ALWAYS AS IDENTITY,
    fee_code           varchar(30)   NOT NULL,
    fee_type           varchar(30)   NOT NULL,
    fee_name           varchar(150)  NOT NULL,
    deposit_product_id bigint,
    calculation_method varchar(10)   NOT NULL,
    fee_amount         numeric(19,4),
    fee_percent        numeric(9,6),
    min_amount         numeric(19,4),
    max_amount         numeric(19,4),
    currency_code      char(3)       NOT NULL DEFAULT 'AZN',
    charge_frequency   varchar(20)   NOT NULL DEFAULT 'ONE_OFF',
    effective_from     date          NOT NULL,
    effective_to       date,
    CONSTRAINT pk_fee_schedule PRIMARY KEY (fee_schedule_id),
    CONSTRAINT uq_fee_schedule UNIQUE (fee_code, effective_from),
    CONSTRAINT fk_fee_schedule__type      FOREIGN KEY (fee_type)           REFERENCES core.lkp_fee_type (code),
    CONSTRAINT fk_fee_schedule__product   FOREIGN KEY (deposit_product_id) REFERENCES core.deposit_product (deposit_product_id),
    CONSTRAINT fk_fee_schedule__frequency FOREIGN KEY (charge_frequency)   REFERENCES core.lkp_frequency (code),
    CONSTRAINT ck_fee_schedule_method CHECK (calculation_method IN ('FLAT', 'PERCENT', 'TIERED')),
    CONSTRAINT ck_fee_schedule_value  CHECK ((calculation_method = 'FLAT' AND fee_amount IS NOT NULL) OR (calculation_method <> 'FLAT' AND fee_percent IS NOT NULL) OR calculation_method = 'TIERED'),
    CONSTRAINT ck_fee_schedule_dates  CHECK (effective_to IS NULL OR effective_to >= effective_from)
);
COMMENT ON TABLE core.fee_schedule IS 'Tariff: fee definitions, optionally product-specific, effective-dated.';

CREATE TABLE core.account_fee (
    account_fee_id   bigint GENERATED ALWAYS AS IDENTITY,
    account_fee_ref  varchar(35)   NOT NULL,
    account_id       bigint        NOT NULL,
    fee_schedule_id  bigint        NOT NULL,
    assessed_on      date          NOT NULL,
    assessed_amount  numeric(19,4) NOT NULL,
    waived_amount    numeric(19,4) NOT NULL DEFAULT 0,
    net_amount       numeric(19,4) GENERATED ALWAYS AS (assessed_amount - waived_amount) STORED,
    currency_code    char(3)       NOT NULL,
    waiver_reason    varchar(300),
    fee_status       varchar(20)   NOT NULL DEFAULT 'ASSESSED',
    trigger_reference varchar(50),
    transaction_ref  varchar(35),
    CONSTRAINT pk_account_fee PRIMARY KEY (account_fee_id),
    CONSTRAINT uq_account_fee_ref UNIQUE (account_fee_ref),
    CONSTRAINT fk_account_fee__account  FOREIGN KEY (account_id)      REFERENCES core.account (account_id),
    CONSTRAINT fk_account_fee__schedule FOREIGN KEY (fee_schedule_id) REFERENCES core.fee_schedule (fee_schedule_id),
    CONSTRAINT ck_account_fee_amounts CHECK (assessed_amount >= 0 AND waived_amount BETWEEN 0 AND assessed_amount),
    CONSTRAINT ck_account_fee_status  CHECK (fee_status IN ('ASSESSED', 'CHARGED', 'WAIVED', 'REVERSED'))
);
COMMENT ON TABLE  core.account_fee IS 'Fees assessed on an account and their charging / waiver outcome. Feeds MVM account.account_fee.';
COMMENT ON COLUMN core.account_fee.trigger_reference IS 'Business event that caused the fee (payment_order_ref, card transaction, statement no).';

CREATE TABLE core.standing_order (
    standing_order_id      bigint GENERATED ALWAYS AS IDENTITY,
    standing_order_no      varchar(20)   NOT NULL,
    account_id             bigint        NOT NULL,
    customer_id            bigint        NOT NULL,
    beneficiary_name       varchar(300)  NOT NULL,
    beneficiary_iban       varchar(34)   NOT NULL,
    beneficiary_bank_code  varchar(11),
    beneficiary_tax_id     varchar(10),
    amount                 numeric(19,4),
    amount_rule            varchar(20)   NOT NULL DEFAULT 'FIXED',
    currency_code          char(3)       NOT NULL,
    frequency              varchar(20)   NOT NULL,
    execution_day          smallint,
    start_date             date          NOT NULL,
    end_date               date,
    next_execution_date    date,
    last_execution_date    date,
    payment_purpose        varchar(350)  NOT NULL,
    order_status           varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    failed_execution_count smallint      NOT NULL DEFAULT 0,
    channel_code           varchar(20),
    CONSTRAINT pk_standing_order PRIMARY KEY (standing_order_id),
    CONSTRAINT uq_standing_order_no UNIQUE (standing_order_no),
    CONSTRAINT fk_standing_order__account   FOREIGN KEY (account_id)  REFERENCES core.account (account_id),
    CONSTRAINT fk_standing_order__customer  FOREIGN KEY (customer_id) REFERENCES core.customer (customer_id),
    CONSTRAINT fk_standing_order__frequency FOREIGN KEY (frequency)   REFERENCES core.lkp_frequency (code),
    CONSTRAINT ck_standing_order_iban   CHECK (beneficiary_iban ~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$'),
    CONSTRAINT ck_standing_order_rule   CHECK (amount_rule IN ('FIXED', 'FULL_BALANCE', 'BALANCE_ABOVE_THRESHOLD', 'LOAN_INSTALMENT')),
    CONSTRAINT ck_standing_order_amount CHECK (amount_rule <> 'FIXED' OR amount > 0),
    CONSTRAINT ck_standing_order_day    CHECK (execution_day IS NULL OR execution_day BETWEEN 1 AND 31),
    CONSTRAINT ck_standing_order_dates  CHECK (end_date IS NULL OR end_date >= start_date),
    CONSTRAINT ck_standing_order_status CHECK (order_status IN ('PENDING_ACTIVATION', 'ACTIVE', 'SUSPENDED', 'CANCELLED', 'EXPIRED'))
);
COMMENT ON TABLE core.standing_order IS 'Customer-instructed recurring transfers from an account (executed by the CBS scheduler; external legs are sent via pay_db). Feeds MVM account.standing_order.';

ALTER TABLE core.account_transaction
    ADD CONSTRAINT fk_account_transaction__standing_order FOREIGN KEY (standing_order_id) REFERENCES core.standing_order (standing_order_id);

CREATE TABLE core.direct_debit_mandate (
    direct_debit_mandate_id bigint GENERATED ALWAYS AS IDENTITY,
    mandate_ref             varchar(35)   NOT NULL,
    account_id              bigint        NOT NULL,
    customer_id             bigint        NOT NULL,
    creditor_name           varchar(300)  NOT NULL,
    creditor_voen           char(10),
    creditor_reference      varchar(35),
    mandate_type            varchar(20)   NOT NULL DEFAULT 'RECURRING',
    max_amount              numeric(19,4),
    currency_code           char(3)       NOT NULL DEFAULT 'AZN',
    frequency               varchar(20),
    signed_on               date          NOT NULL,
    authorisation_method    varchar(20)   NOT NULL,
    valid_from              date          NOT NULL,
    valid_to                date,
    mandate_status          varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    revoked_on              date,
    revocation_reason       varchar(300),
    last_collection_date    date,
    CONSTRAINT pk_direct_debit_mandate PRIMARY KEY (direct_debit_mandate_id),
    CONSTRAINT uq_direct_debit_mandate_ref UNIQUE (mandate_ref),
    CONSTRAINT fk_direct_debit_mandate__account   FOREIGN KEY (account_id)  REFERENCES core.account (account_id),
    CONSTRAINT fk_direct_debit_mandate__customer  FOREIGN KEY (customer_id) REFERENCES core.customer (customer_id),
    CONSTRAINT fk_direct_debit_mandate__frequency FOREIGN KEY (frequency)   REFERENCES core.lkp_frequency (code),
    CONSTRAINT ck_direct_debit_mandate_voen   CHECK (creditor_voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_direct_debit_mandate_type   CHECK (mandate_type IN ('RECURRING', 'ONE_OFF', 'VARIABLE')),
    CONSTRAINT ck_direct_debit_mandate_auth   CHECK (authorisation_method IN ('WET_SIGNATURE', 'ASAN_IMZA', 'SIMA', 'INTERNET_BANKING', 'MOBILE_APP')),
    CONSTRAINT ck_direct_debit_mandate_status CHECK (mandate_status IN ('PENDING', 'ACTIVE', 'SUSPENDED', 'REVOKED', 'EXPIRED')),
    CONSTRAINT ck_direct_debit_mandate_valid  CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE  core.direct_debit_mandate IS 'Customer authorisations allowing a creditor (utility, insurer, the bank''s own loan system) to debit the account. Feeds MVM account.direct_debit_mandate and payment.payment_mandate.';
COMMENT ON COLUMN core.direct_debit_mandate.authorisation_method IS 'ASAN İmza = mobile e-signature; SİMA = digital signature / identity app; or wet signature in branch.';

CREATE TABLE core.statement (
    statement_id       bigint GENERATED ALWAYS AS IDENTITY,
    statement_no       varchar(30)   NOT NULL,
    account_id         bigint        NOT NULL,
    period_start       date          NOT NULL,
    period_end         date          NOT NULL,
    statement_type     varchar(20)   NOT NULL DEFAULT 'PERIODIC',
    opening_balance    numeric(19,4) NOT NULL,
    closing_balance    numeric(19,4) NOT NULL,
    total_debits       numeric(19,4) NOT NULL DEFAULT 0,
    total_credits      numeric(19,4) NOT NULL DEFAULT 0,
    transaction_count  integer       NOT NULL DEFAULT 0,
    interest_earned    numeric(19,4) NOT NULL DEFAULT 0,
    fees_charged       numeric(19,4) NOT NULL DEFAULT 0,
    language_code      char(2)       NOT NULL DEFAULT 'AZ',
    generated_at       timestamptz   NOT NULL DEFAULT now(),
    delivery_channel   varchar(20)   NOT NULL,
    delivery_status    varchar(20)   NOT NULL DEFAULT 'PENDING',
    delivered_at       timestamptz,
    document_uri       varchar(500),
    CONSTRAINT pk_statement PRIMARY KEY (statement_id),
    CONSTRAINT uq_statement_no UNIQUE (statement_no),
    CONSTRAINT fk_statement__account FOREIGN KEY (account_id) REFERENCES core.account (account_id),
    CONSTRAINT ck_statement_period   CHECK (period_end >= period_start),
    CONSTRAINT ck_statement_type     CHECK (statement_type IN ('PERIODIC', 'ON_REQUEST', 'CLOSING', 'ANNUAL')),
    CONSTRAINT ck_statement_lang     CHECK (language_code IN ('AZ', 'EN', 'RU')),
    CONSTRAINT ck_statement_channel  CHECK (delivery_channel IN ('INTERNET_BANKING', 'EMAIL', 'PAPER', 'BRANCH')),
    CONSTRAINT ck_statement_delivery CHECK (delivery_status IN ('PENDING', 'DELIVERED', 'FAILED', 'VIEWED', 'SUPPRESSED'))
);
COMMENT ON TABLE core.statement IS 'Account statements issued to customers (periodic and on request). Feeds MVM account.statement.';
