-- mdm_db : tables
-- Standard audit / soft-delete columns are appended by 03_standard_columns_triggers.sql.

/* ---------------- currency ---------------- */
CREATE TABLE core.currency (
    currency_id        bigint GENERATED ALWAYS AS IDENTITY,
    currency_code      char(3)      NOT NULL,
    numeric_code       char(3)      NOT NULL,
    currency_name_en   varchar(100) NOT NULL,
    currency_name_az   varchar(100),
    symbol             varchar(5),
    minor_unit         smallint     NOT NULL DEFAULT 2,
    is_base_currency   boolean      NOT NULL DEFAULT false,
    is_cbar_quoted     boolean      NOT NULL DEFAULT false,
    is_precious_metal  boolean      NOT NULL DEFAULT false,
    currency_status    varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    effective_from     date,
    effective_to       date,
    CONSTRAINT pk_currency PRIMARY KEY (currency_id),
    CONSTRAINT uq_currency_code UNIQUE (currency_code),
    CONSTRAINT ck_currency_code CHECK (currency_code ~ '^[A-Z]{3}$'),
    CONSTRAINT ck_currency_numeric CHECK (numeric_code ~ '^[0-9]{3}$'),
    CONSTRAINT ck_currency_minor_unit CHECK (minor_unit BETWEEN 0 AND 4),
    CONSTRAINT ck_currency_status CHECK (currency_status IN ('ACTIVE', 'INACTIVE', 'HISTORICAL'))
);
COMMENT ON TABLE  core.currency IS 'ISO 4217 currencies used by the bank. AZN is the base (functional) currency. Feeds MVM reference.currency.';
COMMENT ON COLUMN core.currency.is_base_currency IS 'True only for AZN (manat), the local / reporting currency.';
COMMENT ON COLUMN core.currency.is_cbar_quoted   IS 'True if the Central Bank of the Republic of Azerbaijan (CBAR) publishes an official daily rate for this currency.';
COMMENT ON COLUMN core.currency.is_precious_metal IS 'XAU, XAG, XPT, XPD - CBAR also quotes precious metals.';
CREATE UNIQUE INDEX uq_currency_single_base ON core.currency (is_base_currency) WHERE is_base_currency;

/* ---------------- country ---------------- */
CREATE TABLE core.country (
    country_id                 bigint GENERATED ALWAYS AS IDENTITY,
    iso_alpha3                 char(3)      NOT NULL,
    iso_alpha2                 char(2)      NOT NULL,
    iso_numeric                char(3)      NOT NULL,
    country_name_en            varchar(100) NOT NULL,
    country_name_az            varchar(100),
    official_name_en           varchar(200),
    calling_code               varchar(6),
    currency_code              char(3),
    region                     varchar(50),
    sub_region                 varchar(50),
    iban_length                smallint,
    is_iban_country            boolean      NOT NULL DEFAULT false,
    fatf_blacklist_flag        boolean      NOT NULL DEFAULT false,
    fatf_greylist_flag         boolean      NOT NULL DEFAULT false,
    is_sanctioned_jurisdiction boolean      NOT NULL DEFAULT false,
    is_offshore_zone           boolean      NOT NULL DEFAULT false,
    eu_member_flag             boolean      NOT NULL DEFAULT false,
    cis_member_flag            boolean      NOT NULL DEFAULT false,
    aml_risk_level             varchar(30),
    time_zone                  varchar(50),
    is_active                  boolean      NOT NULL DEFAULT true,
    CONSTRAINT pk_country PRIMARY KEY (country_id),
    CONSTRAINT uq_country_alpha3 UNIQUE (iso_alpha3),
    CONSTRAINT uq_country_alpha2 UNIQUE (iso_alpha2),
    CONSTRAINT ck_country_alpha3 CHECK (iso_alpha3 ~ '^[A-Z]{3}$'),
    CONSTRAINT ck_country_alpha2 CHECK (iso_alpha2 ~ '^[A-Z]{2}$'),
    CONSTRAINT ck_country_numeric CHECK (iso_numeric ~ '^[0-9]{3}$'),
    CONSTRAINT fk_country__currency FOREIGN KEY (currency_code) REFERENCES core.currency (currency_code),
    CONSTRAINT fk_country__aml_risk FOREIGN KEY (aml_risk_level) REFERENCES core.lkp_risk_level (code)
);
COMMENT ON TABLE  core.country IS 'ISO 3166 countries with AML / regulatory attributes. Cross-system key = iso_alpha3 (aligned with MVM). Feeds MVM reference.country and reference.jurisdiction.';
COMMENT ON COLUMN core.country.is_offshore_zone IS 'Country is on the Azerbaijani list of offshore zones / low-tax jurisdictions (Tax Code list).';
COMMENT ON COLUMN core.country.cis_member_flag  IS 'Commonwealth of Independent States member.';

/* ---------------- admin_region ---------------- */
CREATE TABLE core.admin_region (
    admin_region_id   bigint GENERATED ALWAYS AS IDENTITY,
    region_code       varchar(10)  NOT NULL,
    parent_region_id  bigint,
    region_type       varchar(30)  NOT NULL,
    region_name_az    varchar(100) NOT NULL,
    region_name_en    varchar(100),
    country_code      char(3)      NOT NULL DEFAULT 'AZE',
    postal_code_prefix varchar(6),
    is_active         boolean      NOT NULL DEFAULT true,
    CONSTRAINT pk_admin_region PRIMARY KEY (admin_region_id),
    CONSTRAINT uq_admin_region_code UNIQUE (region_code),
    CONSTRAINT fk_admin_region__parent  FOREIGN KEY (parent_region_id) REFERENCES core.admin_region (admin_region_id),
    CONSTRAINT fk_admin_region__type    FOREIGN KEY (region_type)      REFERENCES core.lkp_region_type (code),
    CONSTRAINT fk_admin_region__country FOREIGN KEY (country_code)     REFERENCES core.country (iso_alpha3)
);
COMMENT ON TABLE  core.admin_region IS 'Administrative divisions of Azerbaijan (economic regions > cities / rayons > city districts / settlements). Cross-system key = region_code. Used for addresses, branches and ATMs.';
COMMENT ON COLUMN core.admin_region.postal_code_prefix IS 'Azerbaijani postal codes have the form AZ#### (e.g. AZ1000 Baku).';

/* ---------------- bank_directory ---------------- */
CREATE TABLE core.bank_directory (
    bank_directory_id      bigint GENERATED ALWAYS AS IDENTITY,
    bank_code              char(6),
    swift_bic              varchar(11),
    iban_bank_id           char(4),
    bank_name_en           varchar(200) NOT NULL,
    bank_name_az           varchar(200),
    institution_type       varchar(30)  NOT NULL,
    voen                   char(10),
    country_code           char(3)      NOT NULL,
    city                   varchar(100),
    address_line           varchar(300),
    cbar_correspondent_iban varchar(34),
    lei_code               char(20),
    is_azips_participant   boolean      NOT NULL DEFAULT false,
    is_xohks_participant   boolean      NOT NULL DEFAULT false,
    is_ips_participant     boolean      NOT NULL DEFAULT false,
    is_swift_connected     boolean      NOT NULL DEFAULT false,
    license_number         varchar(30),
    license_status         varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    valid_from             date,
    valid_to               date,
    CONSTRAINT pk_bank_directory PRIMARY KEY (bank_directory_id),
    CONSTRAINT ck_bank_directory_bank_code CHECK (bank_code ~ '^[0-9]{6}$'),
    CONSTRAINT ck_bank_directory_bic  CHECK (swift_bic ~ '^[A-Z]{4}[A-Z]{2}[A-Z0-9]{2}([A-Z0-9]{3})?$'),
    CONSTRAINT ck_bank_directory_iban_id CHECK (iban_bank_id ~ '^[A-Z]{4}$'),
    CONSTRAINT ck_bank_directory_voen CHECK (voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_bank_directory_lei  CHECK (lei_code ~ '^[A-Z0-9]{18}[0-9]{2}$'),
    CONSTRAINT ck_bank_directory_type CHECK (institution_type IN ('CENTRAL_BANK', 'BANK', 'FOREIGN_BANK', 'NON_BANK_CREDIT_ORG', 'PAYMENT_INSTITUTION', 'POSTAL_OPERATOR', 'TREASURY')),
    CONSTRAINT ck_bank_directory_license CHECK (license_status IN ('ACTIVE', 'SUSPENDED', 'REVOKED', 'NOT_APPLICABLE')),
    CONSTRAINT ck_bank_directory_has_key CHECK (bank_code IS NOT NULL OR swift_bic IS NOT NULL),
    CONSTRAINT fk_bank_directory__country FOREIGN KEY (country_code) REFERENCES core.country (iso_alpha3)
);
COMMENT ON TABLE  core.bank_directory IS 'Directory of domestic and foreign financial institutions: CBAR bank code, SWIFT BIC, IBAN bank identifier, payment-system participation. Cross-system keys = bank_code (domestic) / swift_bic (international). Feeds MVM reference.bic_directory and reference.lei_registry.';
COMMENT ON COLUMN core.bank_directory.bank_code       IS 'Six-digit bank code assigned by CBAR to domestic banks (used in AZIPS / XÖHKS messages).';
COMMENT ON COLUMN core.bank_directory.iban_bank_id    IS 'Four-letter bank identifier embedded in AZ IBANs (positions 5-8).';
COMMENT ON COLUMN core.bank_directory.voen            IS 'Taxpayer identification number (VÖEN) of the institution.';
COMMENT ON COLUMN core.bank_directory.cbar_correspondent_iban IS 'Correspondent (settlement) account of the bank at CBAR.';
COMMENT ON COLUMN core.bank_directory.is_azips_participant IS 'Participant of AZIPS - CBAR real-time gross settlement system (large / urgent payments).';
COMMENT ON COLUMN core.bank_directory.is_xohks_participant IS 'Participant of XÖHKS - CBAR low-value payments clearing system (net settlement).';
COMMENT ON COLUMN core.bank_directory.is_ips_participant   IS 'Participant of the CBAR Instant Payment System (24/7 instant transfers with alias lookup).';

/* ---------------- exchange_rate ---------------- */
CREATE TABLE core.exchange_rate (
    exchange_rate_id    bigint GENERATED ALWAYS AS IDENTITY,
    rate_date           date          NOT NULL,
    rate_type           varchar(30)   NOT NULL,
    currency_code       char(3)       NOT NULL,
    quote_currency_code char(3)       NOT NULL DEFAULT 'AZN',
    nominal             integer       NOT NULL DEFAULT 1,
    rate                numeric(19,8) NOT NULL,
    valid_from          timestamptz   NOT NULL,
    valid_to            timestamptz,
    published_at        timestamptz,
    rate_source         varchar(20)   NOT NULL,
    rate_status         varchar(20)   NOT NULL DEFAULT 'FINAL',
    CONSTRAINT pk_exchange_rate PRIMARY KEY (exchange_rate_id),
    CONSTRAINT uq_exchange_rate UNIQUE (rate_type, currency_code, quote_currency_code, valid_from),
    CONSTRAINT ck_exchange_rate_positive CHECK (rate > 0 AND nominal > 0),
    CONSTRAINT ck_exchange_rate_validity CHECK (valid_to IS NULL OR valid_to > valid_from),
    CONSTRAINT ck_exchange_rate_source CHECK (rate_source IN ('CBAR', 'TREASURY_DESK', 'BLOOMBERG', 'REFINITIV', 'MANUAL')),
    CONSTRAINT ck_exchange_rate_status CHECK (rate_status IN ('PRELIMINARY', 'FINAL', 'CORRECTED', 'CANCELLED')),
    CONSTRAINT fk_exchange_rate__type  FOREIGN KEY (rate_type)           REFERENCES core.lkp_rate_type (code),
    CONSTRAINT fk_exchange_rate__ccy   FOREIGN KEY (currency_code)       REFERENCES core.currency (currency_code),
    CONSTRAINT fk_exchange_rate__quote FOREIGN KEY (quote_currency_code) REFERENCES core.currency (currency_code)
);
COMMENT ON TABLE  core.exchange_rate IS 'Exchange rates: CBAR official daily rates and the bank''s own buy/sell rates (intraday changes = new row with new valid_from). Feeds MVM reference.exchange_rate.';
COMMENT ON COLUMN core.exchange_rate.nominal IS 'Number of currency units the rate is quoted for (e.g. 100 for JPY / RUB).';
COMMENT ON COLUMN core.exchange_rate.rate    IS 'Quote-currency amount (normally AZN) for <nominal> units of currency_code.';

/* ---------------- rate_benchmark ---------------- */
CREATE TABLE core.rate_benchmark (
    rate_benchmark_id   bigint GENERATED ALWAYS AS IDENTITY,
    benchmark_code      varchar(30)  NOT NULL,
    benchmark_name      varchar(150) NOT NULL,
    benchmark_type      varchar(30)  NOT NULL,
    currency_code       char(3)      NOT NULL,
    tenor               varchar(10),
    administrator_name  varchar(150),
    day_count_convention varchar(30),
    publication_source  varchar(200),
    benchmark_status    varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    effective_from      date,
    discontinued_on     date,
    CONSTRAINT pk_rate_benchmark PRIMARY KEY (rate_benchmark_id),
    CONSTRAINT uq_rate_benchmark_code UNIQUE (benchmark_code),
    CONSTRAINT ck_rate_benchmark_status CHECK (benchmark_status IN ('ACTIVE', 'SUSPENDED', 'DISCONTINUED')),
    CONSTRAINT fk_rate_benchmark__type FOREIGN KEY (benchmark_type)       REFERENCES core.lkp_benchmark_type (code),
    CONSTRAINT fk_rate_benchmark__ccy  FOREIGN KEY (currency_code)        REFERENCES core.currency (currency_code),
    CONSTRAINT fk_rate_benchmark__dcc  FOREIGN KEY (day_count_convention) REFERENCES core.lkp_day_count_convention (code)
);
COMMENT ON TABLE core.rate_benchmark IS 'Interest-rate benchmarks used for pricing floating-rate products (e.g. CBAR refinancing rate, corridor bounds, SOFR, EURIBOR, bank base rate). Cross-system key = benchmark_code. Feeds MVM reference.rate_benchmark.';

CREATE TABLE core.benchmark_rate_fixing (
    benchmark_rate_fixing_id bigint GENERATED ALWAYS AS IDENTITY,
    rate_benchmark_id        bigint       NOT NULL,
    fixing_date              date         NOT NULL,
    rate_percent             numeric(9,6) NOT NULL,
    published_at             timestamptz,
    revision_no              smallint     NOT NULL DEFAULT 0,
    fixing_status            varchar(20)  NOT NULL DEFAULT 'FINAL',
    decision_reference       varchar(100),
    CONSTRAINT pk_benchmark_rate_fixing PRIMARY KEY (benchmark_rate_fixing_id),
    CONSTRAINT uq_benchmark_rate_fixing UNIQUE (rate_benchmark_id, fixing_date, revision_no),
    CONSTRAINT ck_benchmark_rate_fixing_status CHECK (fixing_status IN ('PRELIMINARY', 'FINAL', 'CORRECTED', 'WITHDRAWN')),
    CONSTRAINT fk_benchmark_rate_fixing__benchmark FOREIGN KEY (rate_benchmark_id) REFERENCES core.rate_benchmark (rate_benchmark_id)
);
COMMENT ON TABLE  core.benchmark_rate_fixing IS 'Published values of a benchmark per date (a CBAR rate decision is effective from its fixing_date until the next fixing). Feeds MVM reference.benchmark_rate_fixing.';
COMMENT ON COLUMN core.benchmark_rate_fixing.decision_reference IS 'Reference of the CBAR Management Board decision or other publication.';

/* ---------------- holiday calendar ---------------- */
CREATE TABLE core.holiday_calendar (
    holiday_calendar_id  bigint GENERATED ALWAYS AS IDENTITY,
    calendar_code        varchar(20)  NOT NULL,
    calendar_name        varchar(150) NOT NULL,
    country_code         char(3),
    currency_code        char(3),
    weekend_pattern      varchar(20)  NOT NULL DEFAULT 'SAT_SUN',
    time_zone            varchar(50)  NOT NULL DEFAULT 'Asia/Baku',
    applies_to_payments  boolean      NOT NULL DEFAULT true,
    applies_to_loans     boolean      NOT NULL DEFAULT true,
    is_default           boolean      NOT NULL DEFAULT false,
    calendar_status      varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_holiday_calendar PRIMARY KEY (holiday_calendar_id),
    CONSTRAINT uq_holiday_calendar_code UNIQUE (calendar_code),
    CONSTRAINT ck_holiday_calendar_weekend CHECK (weekend_pattern IN ('SAT_SUN', 'FRI_SAT', 'SUN', 'NONE')),
    CONSTRAINT ck_holiday_calendar_status  CHECK (calendar_status IN ('ACTIVE', 'INACTIVE')),
    CONSTRAINT fk_holiday_calendar__country FOREIGN KEY (country_code)  REFERENCES core.country (iso_alpha3),
    CONSTRAINT fk_holiday_calendar__ccy     FOREIGN KEY (currency_code) REFERENCES core.currency (currency_code)
);
COMMENT ON TABLE core.holiday_calendar IS 'Business-day calendars (e.g. AZ_BANKING, AZIPS, XOHKS, IPS, USD_FED, EUR_TARGET2). Cross-system key = calendar_code. Feeds MVM reference.holiday_calendar.';

CREATE TABLE core.holiday_date (
    holiday_date_id     bigint GENERATED ALWAYS AS IDENTITY,
    holiday_calendar_id bigint       NOT NULL,
    calendar_date       date         NOT NULL,
    day_type            varchar(30)  NOT NULL,
    holiday_name_en     varchar(150),
    holiday_name_az     varchar(150),
    observance_rule     varchar(20)  NOT NULL DEFAULT 'FIXED',
    decree_reference    varchar(150),
    is_business_day     boolean      NOT NULL DEFAULT false,
    affects_settlement  boolean      NOT NULL DEFAULT true,
    CONSTRAINT pk_holiday_date PRIMARY KEY (holiday_date_id),
    CONSTRAINT uq_holiday_date UNIQUE (holiday_calendar_id, calendar_date),
    CONSTRAINT ck_holiday_date_rule CHECK (observance_rule IN ('FIXED', 'LUNAR', 'TRANSFERRED', 'DECREE')),
    CONSTRAINT fk_holiday_date__calendar FOREIGN KEY (holiday_calendar_id) REFERENCES core.holiday_calendar (holiday_calendar_id),
    CONSTRAINT fk_holiday_date__day_type FOREIGN KEY (day_type)            REFERENCES core.lkp_day_type (code)
);
COMMENT ON TABLE  core.holiday_date IS 'Exceptions to the weekend pattern: holidays (incl. lunar Ramazan / Qurban bayramı), rest days transferred by Cabinet of Ministers decision, and weekends declared working days. Feeds MVM reference.holiday_date.';
COMMENT ON COLUMN core.holiday_date.is_business_day IS 'True for WORKING_WEEKEND rows, false for holidays / transferred rest days.';

/* ---------------- industry_code ---------------- */
CREATE TABLE core.industry_code (
    industry_code_id        bigint GENERATED ALWAYS AS IDENTITY,
    classification_system   varchar(30)  NOT NULL,
    code_value              varchar(10)  NOT NULL,
    parent_industry_code_id bigint,
    hierarchy_level         smallint     NOT NULL,
    section_code            char(1),
    name_en                 varchar(300) NOT NULL,
    name_az                 varchar(300),
    high_risk_industry_flag boolean      NOT NULL DEFAULT false,
    aml_risk_level          varchar(30),
    effective_from          date,
    effective_to            date,
    code_status             varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_industry_code PRIMARY KEY (industry_code_id),
    CONSTRAINT uq_industry_code UNIQUE (classification_system, code_value),
    CONSTRAINT ck_industry_code_level  CHECK (hierarchy_level BETWEEN 1 AND 6),
    CONSTRAINT ck_industry_code_status CHECK (code_status IN ('ACTIVE', 'DEPRECATED', 'SUPERSEDED')),
    CONSTRAINT fk_industry_code__system FOREIGN KEY (classification_system)   REFERENCES core.lkp_classification_system (code),
    CONSTRAINT fk_industry_code__parent FOREIGN KEY (parent_industry_code_id) REFERENCES core.industry_code (industry_code_id),
    CONSTRAINT fk_industry_code__risk   FOREIGN KEY (aml_risk_level)          REFERENCES core.lkp_risk_level (code)
);
COMMENT ON TABLE core.industry_code IS 'Industry / economic-activity classifiers (IFNT, NACE Rev.2, MCC) in a parent-child hierarchy. Cross-system key = (classification_system, code_value). Feeds MVM reference.industry_code.';

/* ---------------- product_type (bank product catalogue) ---------------- */
CREATE TABLE core.product_type (
    product_type_id         bigint GENERATED ALWAYS AS IDENTITY,
    product_type_code       varchar(30)  NOT NULL,
    product_family          varchar(30)  NOT NULL,
    product_name_en         varchar(150) NOT NULL,
    product_name_az         varchar(150),
    owning_system           varchar(10)  NOT NULL,
    customer_type_scope     varchar(20)  NOT NULL,
    currency_scope          varchar(20)  NOT NULL DEFAULT 'MULTI_CURRENCY',
    is_interest_bearing     boolean      NOT NULL DEFAULT false,
    is_adif_insurable       boolean      NOT NULL DEFAULT false,
    kyc_requirement_level   varchar(20)  NOT NULL DEFAULT 'STANDARD',
    cbar_reporting_category varchar(30),
    ifrs9_measurement       varchar(20)  NOT NULL DEFAULT 'NOT_APPLICABLE',
    product_status          varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    launched_on             date,
    withdrawn_on            date,
    CONSTRAINT pk_product_type PRIMARY KEY (product_type_id),
    CONSTRAINT uq_product_type_code UNIQUE (product_type_code),
    CONSTRAINT ck_product_type_owner  CHECK (owning_system IN ('CBS', 'LOS', 'PAY')),
    CONSTRAINT ck_product_type_scope  CHECK (customer_type_scope IN ('INDIVIDUAL', 'BUSINESS', 'ALL')),
    CONSTRAINT ck_product_type_ccy    CHECK (currency_scope IN ('AZN_ONLY', 'MULTI_CURRENCY')),
    CONSTRAINT ck_product_type_kyc    CHECK (kyc_requirement_level IN ('SIMPLIFIED', 'STANDARD', 'ENHANCED')),
    CONSTRAINT ck_product_type_ifrs9  CHECK (ifrs9_measurement IN ('AMORTISED_COST', 'FVOCI', 'FVTPL', 'NOT_APPLICABLE')),
    CONSTRAINT ck_product_type_status CHECK (product_status IN ('DRAFT', 'ACTIVE', 'SUSPENDED', 'WITHDRAWN')),
    CONSTRAINT fk_product_type__family FOREIGN KEY (product_family) REFERENCES core.lkp_product_family (code)
);
COMMENT ON TABLE  core.product_type IS 'Bank-wide product catalogue (master). Operational product definitions live in CBS (deposit_product), LOS (loan_product) and PAY (card_product) and reference product_type_code. Feeds MVM reference.product_type.';
COMMENT ON COLUMN core.product_type.is_adif_insurable IS 'Deposits of this product type are eligible for protection by the Azerbaijan Deposit Insurance Fund (ADIF).';
COMMENT ON COLUMN core.product_type.owning_system     IS 'Source system that services the product: CBS (deposits / accounts), LOS (loans), PAY (cards, payment services).';
