-- chn_db : tables
-- Standard audit / soft-delete columns are appended by 03_standard_columns_triggers.sql.
-- Cross-system references (no FK, business key only):
--   cif_no, account_no -> cbs_db ; card_token -> pay_db ; region_code, currency_code, calendar_code -> mdm_db

CREATE TABLE core.channel (
    channel_id                 bigint GENERATED ALWAYS AS IDENTITY,
    channel_code               varchar(20)  NOT NULL,
    channel_type               varchar(30)  NOT NULL,
    channel_name               varchar(100) NOT NULL,
    description                varchar(500),
    is_assisted                boolean      NOT NULL DEFAULT false,
    supports_account_opening   boolean      NOT NULL DEFAULT false,
    supports_payments          boolean      NOT NULL DEFAULT false,
    supports_loan_origination  boolean      NOT NULL DEFAULT false,
    is_24x7                    boolean      NOT NULL DEFAULT false,
    calendar_code              varchar(20),
    launched_on                date,
    retired_on                 date,
    channel_status             varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_channel PRIMARY KEY (channel_id),
    CONSTRAINT uq_channel_code UNIQUE (channel_code),
    CONSTRAINT fk_channel__type FOREIGN KEY (channel_type) REFERENCES core.lkp_channel_type (code),
    CONSTRAINT ck_channel_code   CHECK (channel_code ~ '^[A-Z0-9_]+$'),
    CONSTRAINT ck_channel_status CHECK (channel_status IN ('PLANNED', 'ACTIVE', 'MAINTENANCE', 'RETIRED'))
);
COMMENT ON TABLE core.channel IS 'Catalogue of customer channels (BRANCH, ATM, IB, MB, CONTACT_CENTER ...). Cross-system key = channel_code (stamped on postings, payments, applications in the other systems). Feeds MVM channel.channel.';

CREATE TABLE core.branch (
    branch_id           bigint GENERATED ALWAYS AS IDENTITY,
    branch_code         varchar(10)  NOT NULL,
    branch_name_az      varchar(150) NOT NULL,
    branch_name_en      varchar(150),
    branch_type         varchar(20)  NOT NULL,
    parent_branch_id    bigint,
    cbar_branch_code    varchar(10),
    region_code         varchar(10)  NOT NULL,
    city                varchar(100) NOT NULL,
    address_line        varchar(300) NOT NULL,
    postal_code         varchar(10),
    latitude            numeric(9,6),
    longitude           numeric(9,6),
    phone               varchar(16),
    email               varchar(254),
    weekday_hours       varchar(50),
    saturday_hours      varchar(50),
    has_cash_desk       boolean      NOT NULL DEFAULT true,
    has_safe_deposit    boolean      NOT NULL DEFAULT false,
    is_wheelchair_accessible boolean NOT NULL DEFAULT false,
    manager_employee_id bigint,
    opened_on           date         NOT NULL,
    closed_on           date,
    branch_status       varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_branch PRIMARY KEY (branch_id),
    CONSTRAINT uq_branch_code UNIQUE (branch_code),
    CONSTRAINT fk_branch__parent FOREIGN KEY (parent_branch_id) REFERENCES core.branch (branch_id),
    CONSTRAINT ck_branch_type   CHECK (branch_type IN ('HEAD_OFFICE', 'BRANCH', 'SUB_BRANCH', 'SERVICE_POINT', 'DIGITAL')),
    CONSTRAINT ck_branch_postal CHECK (postal_code ~ '^AZ[0-9]{4}$'),
    CONSTRAINT ck_branch_phone  CHECK (phone ~ '^\+[1-9][0-9]{6,14}$'),
    CONSTRAINT ck_branch_status CHECK (branch_status IN ('PLANNED', 'ACTIVE', 'TEMPORARILY_CLOSED', 'CLOSED'))
);
COMMENT ON TABLE  core.branch IS 'Bank organisational units serving customers: head office, branches (filial), sub-branches (şöbə) and service points. Cross-system key = branch_code. Feeds MVM channel.branch.';
COMMENT ON COLUMN core.branch.cbar_branch_code IS 'Code under which the unit is registered with CBAR (if applicable).';
COMMENT ON COLUMN core.branch.region_code      IS '-> mdm_db.admin_region.region_code';

CREATE TABLE core.employee (
    employee_id     bigint GENERATED ALWAYS AS IDENTITY,
    employee_code   varchar(20)  NOT NULL,
    last_name       varchar(100) NOT NULL,
    first_name      varchar(100) NOT NULL,
    patronymic      varchar(100),
    employee_role   varchar(30)  NOT NULL,
    job_title       varchar(150),
    branch_id       bigint       NOT NULL,
    email           varchar(254),
    hired_on        date,
    terminated_on   date,
    employee_status varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_employee PRIMARY KEY (employee_id),
    CONSTRAINT uq_employee_code UNIQUE (employee_code),
    CONSTRAINT fk_employee__branch FOREIGN KEY (branch_id)     REFERENCES core.branch (branch_id),
    CONSTRAINT fk_employee__role   FOREIGN KEY (employee_role) REFERENCES core.lkp_employee_role (code),
    CONSTRAINT ck_employee_status  CHECK (employee_status IN ('ACTIVE', 'ON_LEAVE', 'TERMINATED'))
);
COMMENT ON TABLE core.employee IS 'Customer-facing staff (tellers, RMs, credit officers, agents) as needed by the channels; the HR system remains the system of record. Cross-system key = employee_code.';

ALTER TABLE core.branch
    ADD CONSTRAINT fk_branch__manager FOREIGN KEY (manager_employee_id) REFERENCES core.employee (employee_id);

CREATE TABLE core.atm (
    atm_id                bigint GENERATED ALWAYS AS IDENTITY,
    atm_code              varchar(16)   NOT NULL,
    branch_id             bigint,
    location_type         varchar(20)   NOT NULL,
    location_name         varchar(150),
    region_code           varchar(10)   NOT NULL,
    city                  varchar(100)  NOT NULL,
    address_line          varchar(300)  NOT NULL,
    latitude              numeric(9,6),
    longitude             numeric(9,6),
    manufacturer          varchar(50),
    model                 varchar(50),
    serial_number         varchar(50),
    supports_cash_in      boolean       NOT NULL DEFAULT false,
    supports_contactless  boolean       NOT NULL DEFAULT true,
    supports_cardless_qr  boolean       NOT NULL DEFAULT false,
    dispensed_currencies  varchar(20)   NOT NULL DEFAULT 'AZN',
    max_withdrawal_amount numeric(19,4),
    is_24x7               boolean       NOT NULL DEFAULT false,
    installed_on          date,
    decommissioned_on     date,
    last_replenished_at   timestamptz,
    operational_status    varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_atm PRIMARY KEY (atm_id),
    CONSTRAINT uq_atm_code UNIQUE (atm_code),
    CONSTRAINT fk_atm__branch FOREIGN KEY (branch_id) REFERENCES core.branch (branch_id),
    CONSTRAINT ck_atm_location CHECK (location_type IN ('BRANCH_LOBBY', 'BRANCH_WALL', 'SHOPPING_MALL', 'METRO', 'OFFICE', 'STANDALONE', 'DRIVE_THROUGH')),
    CONSTRAINT ck_atm_ccy      CHECK (dispensed_currencies ~ '^[A-Z]{3}(,[A-Z]{3})*$'),
    CONSTRAINT ck_atm_status   CHECK (operational_status IN ('PLANNED', 'ACTIVE', 'OUT_OF_SERVICE', 'MAINTENANCE', 'DECOMMISSIONED'))
);
COMMENT ON TABLE  core.atm IS 'ATMs owned / operated by the bank. Cross-system key = atm_code (terminal id). Feeds MVM channel.atm.';
COMMENT ON COLUMN core.atm.dispensed_currencies IS 'Comma-separated ISO currency codes dispensed (e.g. AZN,USD).';

CREATE TABLE core.atm_transaction (
    atm_transaction_id    bigint GENERATED ALWAYS AS IDENTITY,
    transaction_at        timestamptz   NOT NULL,
    atm_transaction_ref   varchar(35)   NOT NULL,
    atm_id                bigint        NOT NULL,
    card_token            varchar(64),
    masked_pan            varchar(19),
    cif_no                varchar(10),
    account_no            varchar(20),
    is_on_us              boolean       NOT NULL,
    transaction_type      varchar(20)   NOT NULL,
    entry_mode            varchar(20)   NOT NULL,
    requested_amount      numeric(19,4),
    dispensed_amount      numeric(19,4),
    deposited_amount      numeric(19,4),
    currency_code         char(3)       NOT NULL DEFAULT 'AZN',
    fee_amount            numeric(19,4) NOT NULL DEFAULT 0,
    response_code         char(2)       NOT NULL,
    authorisation_code    varchar(6),
    rrn                   varchar(12),
    transaction_status    varchar(20)   NOT NULL,
    is_reversal           boolean       NOT NULL DEFAULT false,
    original_atm_transaction_ref varchar(35),
    pay_card_transaction_ref varchar(35),
    CONSTRAINT pk_atm_transaction PRIMARY KEY (atm_transaction_id, transaction_at),
    CONSTRAINT uq_atm_transaction_ref UNIQUE (atm_transaction_ref, transaction_at),
    CONSTRAINT fk_atm_transaction__atm FOREIGN KEY (atm_id) REFERENCES core.atm (atm_id),
    CONSTRAINT ck_atm_transaction_cif    CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_atm_transaction_type   CHECK (transaction_type IN ('CASH_WITHDRAWAL', 'CASH_DEPOSIT', 'BALANCE_INQUIRY', 'MINI_STATEMENT', 'PIN_CHANGE', 'TRANSFER', 'BILL_PAYMENT')),
    CONSTRAINT ck_atm_transaction_entry  CHECK (entry_mode IN ('CHIP', 'CONTACTLESS', 'MAGSTRIPE', 'CARDLESS_QR', 'CARDLESS_CODE')),
    CONSTRAINT ck_atm_transaction_status CHECK (transaction_status IN ('APPROVED', 'DECLINED', 'REVERSED', 'TIMEOUT', 'PARTIAL_DISPENSE')),
    CONSTRAINT ck_atm_transaction_card   CHECK (card_token IS NOT NULL OR entry_mode LIKE 'CARDLESS%'),
    CONSTRAINT ck_atm_transaction_amts   CHECK (coalesce(dispensed_amount, 0) >= 0 AND coalesce(deposited_amount, 0) >= 0 AND fee_amount >= 0)
) PARTITION BY RANGE (transaction_at);
COMMENT ON TABLE  core.atm_transaction IS 'Device-level journal of transactions at own ATMs (incl. not-on-us cards). Monthly range-partitioned by transaction_at. The financial card leg is in pay_db.card_transaction. Feeds MVM channel.atm_transaction.';
COMMENT ON COLUMN core.atm_transaction.pay_card_transaction_ref IS '-> pay_db.card_transaction.card_transaction_ref';

CALL core.ensure_monthly_partitions('core.atm_transaction', DATE '2026-01-01', 24);

CREATE TABLE core.digital_application (
    digital_application_id bigint GENERATED ALWAYS AS IDENTITY,
    app_code          varchar(30)  NOT NULL,
    channel_id        bigint       NOT NULL,
    platform          varchar(10)  NOT NULL,
    app_version       varchar(20)  NOT NULL,
    min_supported_version varchar(20),
    released_on       date,
    retired_on        date,
    app_status        varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_digital_application PRIMARY KEY (digital_application_id),
    CONSTRAINT uq_digital_application UNIQUE (app_code, app_version),
    CONSTRAINT fk_digital_application__channel FOREIGN KEY (channel_id) REFERENCES core.channel (channel_id),
    CONSTRAINT ck_digital_application_platform CHECK (platform IN ('IOS', 'ANDROID', 'WEB', 'API')),
    CONSTRAINT ck_digital_application_status   CHECK (app_status IN ('BETA', 'ACTIVE', 'DEPRECATED', 'RETIRED'))
);
COMMENT ON TABLE core.digital_application IS 'Released versions of the bank''s digital front-ends (mobile apps, internet banking web, partner APIs). Feeds MVM channel.digital_channel.';

CREATE TABLE core.digital_user (
    digital_user_id     bigint GENERATED ALWAYS AS IDENTITY,
    login_name          varchar(64)  NOT NULL,
    cif_no              varchar(10)  NOT NULL,
    user_type           varchar(20)  NOT NULL DEFAULT 'RETAIL',
    enrolled_at         timestamptz  NOT NULL DEFAULT now(),
    enrolment_channel_code varchar(20),
    enrolment_branch_code  varchar(10),
    auth_method         varchar(20)  NOT NULL DEFAULT 'PASSWORD_OTP',
    mfa_enabled         boolean      NOT NULL DEFAULT true,
    biometric_enabled   boolean      NOT NULL DEFAULT false,
    preferred_language  char(2)      NOT NULL DEFAULT 'AZ',
    registered_mobile   varchar(16),
    last_login_at       timestamptz,
    failed_login_count  smallint     NOT NULL DEFAULT 0,
    user_status         varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    status_reason       varchar(300),
    CONSTRAINT pk_digital_user PRIMARY KEY (digital_user_id),
    CONSTRAINT ck_digital_user_cif    CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_digital_user_type   CHECK (user_type IN ('RETAIL', 'BUSINESS_ADMIN', 'BUSINESS_OPERATOR')),
    CONSTRAINT ck_digital_user_auth   CHECK (auth_method IN ('PASSWORD_OTP', 'PASSWORD_ONLY', 'BIOMETRIC', 'ASAN_IMZA', 'SIMA')),
    CONSTRAINT ck_digital_user_lang   CHECK (preferred_language IN ('AZ', 'EN', 'RU')),
    CONSTRAINT ck_digital_user_mobile CHECK (registered_mobile ~ '^\+[1-9][0-9]{6,14}$'),
    CONSTRAINT ck_digital_user_status CHECK (user_status IN ('PENDING_ACTIVATION', 'ACTIVE', 'LOCKED', 'SUSPENDED', 'CLOSED'))
);
COMMENT ON TABLE core.digital_user IS 'Internet / mobile banking enrolment of a customer (business customers may have several users). Feeds MVM customer.individual_profile (digital enrolment) and channel.session.';

CREATE TABLE core.digital_device (
    digital_device_id   bigint GENERATED ALWAYS AS IDENTITY,
    digital_user_id     bigint       NOT NULL,
    device_fingerprint  varchar(128) NOT NULL,
    device_type         varchar(10)  NOT NULL,
    os_name             varchar(30),
    os_version          varchar(30),
    device_model        varchar(100),
    is_trusted          boolean      NOT NULL DEFAULT false,
    is_rooted           boolean      NOT NULL DEFAULT false,
    registered_at       timestamptz  NOT NULL DEFAULT now(),
    last_seen_at        timestamptz,
    device_status       varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_digital_device PRIMARY KEY (digital_device_id),
    CONSTRAINT uq_digital_device UNIQUE (digital_user_id, device_fingerprint),
    CONSTRAINT fk_digital_device__user FOREIGN KEY (digital_user_id) REFERENCES core.digital_user (digital_user_id),
    CONSTRAINT ck_digital_device_type   CHECK (device_type IN ('MOBILE', 'TABLET', 'DESKTOP', 'WEARABLE')),
    CONSTRAINT ck_digital_device_status CHECK (device_status IN ('ACTIVE', 'BLOCKED', 'REMOVED'))
);
COMMENT ON TABLE core.digital_device IS 'Devices registered / bound to a digital user (trusted-device binding for strong authentication).';

CREATE TABLE core.digital_session (
    digital_session_id     bigint GENERATED ALWAYS AS IDENTITY,
    session_ref            varchar(64)  NOT NULL,
    digital_user_id        bigint       NOT NULL,
    digital_device_id      bigint,
    digital_application_id bigint       NOT NULL,
    started_at             timestamptz  NOT NULL,
    ended_at               timestamptz,
    ip_address             inet,
    geo_country_code       char(3),
    auth_method            varchar(20)  NOT NULL,
    auth_level             varchar(10)  NOT NULL,
    end_reason             varchar(20),
    CONSTRAINT pk_digital_session PRIMARY KEY (digital_session_id),
    CONSTRAINT uq_digital_session_ref UNIQUE (session_ref),
    CONSTRAINT fk_digital_session__user   FOREIGN KEY (digital_user_id)        REFERENCES core.digital_user (digital_user_id),
    CONSTRAINT fk_digital_session__device FOREIGN KEY (digital_device_id)      REFERENCES core.digital_device (digital_device_id),
    CONSTRAINT fk_digital_session__app    FOREIGN KEY (digital_application_id) REFERENCES core.digital_application (digital_application_id),
    CONSTRAINT ck_digital_session_level  CHECK (auth_level IN ('BASIC', 'STRONG')),
    CONSTRAINT ck_digital_session_end    CHECK (end_reason IN ('LOGOUT', 'TIMEOUT', 'TERMINATED', 'ERROR')),
    CONSTRAINT ck_digital_session_period CHECK (ended_at IS NULL OR ended_at >= started_at)
);
COMMENT ON TABLE core.digital_session IS 'Authenticated internet / mobile banking sessions. Cross-system key = session_ref (stamped on payments created in the session). Feeds MVM channel.session.';

CREATE TABLE core.login_event (
    login_event_id      bigint GENERATED ALWAYS AS IDENTITY,
    event_at            timestamptz  NOT NULL,
    login_name_attempted varchar(64) NOT NULL,
    digital_user_id     bigint,
    digital_device_id   bigint,
    digital_session_id  bigint,
    ip_address          inet,
    auth_method         varchar(20),
    outcome             varchar(20)  NOT NULL,
    failure_reason      varchar(100),
    risk_score          smallint,
    CONSTRAINT pk_login_event PRIMARY KEY (login_event_id, event_at),
    CONSTRAINT fk_login_event__user    FOREIGN KEY (digital_user_id)    REFERENCES core.digital_user (digital_user_id),
    CONSTRAINT fk_login_event__device  FOREIGN KEY (digital_device_id)  REFERENCES core.digital_device (digital_device_id),
    CONSTRAINT fk_login_event__session FOREIGN KEY (digital_session_id) REFERENCES core.digital_session (digital_session_id),
    CONSTRAINT ck_login_event_outcome CHECK (outcome IN ('SUCCESS', 'FAILED_PASSWORD', 'FAILED_OTP', 'FAILED_BIOMETRIC', 'USER_LOCKED', 'BLOCKED_BY_RISK', 'UNKNOWN_USER')),
    CONSTRAINT ck_login_event_risk    CHECK (risk_score IS NULL OR risk_score BETWEEN 0 AND 999)
) PARTITION BY RANGE (event_at);
COMMENT ON TABLE core.login_event IS 'Every login attempt (successful or not) - security monitoring and fraud features. Monthly range-partitioned by event_at. Feeds MVM channel.session (authentication attributes).';

CALL core.ensure_monthly_partitions('core.login_event', DATE '2026-01-01', 24);

CREATE TABLE core.interaction (
    interaction_id     bigint GENERATED ALWAYS AS IDENTITY,
    interaction_ref    varchar(30)  NOT NULL,
    cif_no             varchar(10),
    channel_id         bigint       NOT NULL,
    interaction_type   varchar(30)  NOT NULL,
    direction          varchar(10)  NOT NULL DEFAULT 'INBOUND',
    branch_id          bigint,
    atm_id             bigint,
    digital_session_id bigint,
    employee_id        bigint,
    started_at         timestamptz  NOT NULL,
    ended_at           timestamptz,
    duration_seconds   integer GENERATED ALWAYS AS (CASE WHEN ended_at IS NULL THEN NULL ELSE extract(epoch FROM ended_at - started_at)::integer END) STORED,
    subject            varchar(300),
    product_type_code  varchar(30),
    account_no         varchar(20),
    related_ref        varchar(50),
    outcome            varchar(20),
    is_complaint       boolean      NOT NULL DEFAULT false,
    sla_target_minutes integer,
    sla_met            boolean,
    satisfaction_score smallint,
    CONSTRAINT pk_interaction PRIMARY KEY (interaction_id),
    CONSTRAINT uq_interaction_ref UNIQUE (interaction_ref),
    CONSTRAINT fk_interaction__channel  FOREIGN KEY (channel_id)         REFERENCES core.channel (channel_id),
    CONSTRAINT fk_interaction__type     FOREIGN KEY (interaction_type)   REFERENCES core.lkp_interaction_type (code),
    CONSTRAINT fk_interaction__branch   FOREIGN KEY (branch_id)          REFERENCES core.branch (branch_id),
    CONSTRAINT fk_interaction__atm      FOREIGN KEY (atm_id)             REFERENCES core.atm (atm_id),
    CONSTRAINT fk_interaction__session  FOREIGN KEY (digital_session_id) REFERENCES core.digital_session (digital_session_id),
    CONSTRAINT fk_interaction__employee FOREIGN KEY (employee_id)        REFERENCES core.employee (employee_id),
    CONSTRAINT ck_interaction_cif       CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_interaction_direction CHECK (direction IN ('INBOUND', 'OUTBOUND')),
    CONSTRAINT ck_interaction_outcome   CHECK (outcome IN ('RESOLVED', 'UNRESOLVED', 'ESCALATED', 'FOLLOW_UP', 'ABANDONED')),
    CONSTRAINT ck_interaction_period    CHECK (ended_at IS NULL OR ended_at >= started_at),
    CONSTRAINT ck_interaction_csat      CHECK (satisfaction_score IS NULL OR satisfaction_score BETWEEN 1 AND 5)
);
COMMENT ON TABLE  core.interaction IS 'Customer contacts across assisted and digital channels (branch visit, call, chat, complaint, service request). Feeds MVM channel.interaction.';
COMMENT ON COLUMN core.interaction.related_ref IS 'Business key of a related record in another system (payment_order_ref, application_no, card_token ...).';
