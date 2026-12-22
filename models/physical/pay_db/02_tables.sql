-- pay_db : tables
-- Standard audit / soft-delete columns are appended by 03_standard_columns_triggers.sql.
-- Cross-system references (no FK, business key only):
--   cif_no, account_no / iban                -> cbs_db
--   bank_code / swift_bic, currency_code, country_code, product_type_code, industry code -> mdm_db
--   channel_code, branch_code, session_ref, atm_code -> chn_db
--   loan_account_no                           -> los_db

/* =====================================================================================
   PAYMENT INFRASTRUCTURE
   ===================================================================================== */
CREATE TABLE core.payment_rail (
    payment_rail_id      bigint GENERATED ALWAYS AS IDENTITY,
    rail_code            varchar(20)   NOT NULL,
    rail_name            varchar(150)  NOT NULL,
    operator_name        varchar(150)  NOT NULL,
    settlement_model     varchar(20)   NOT NULL,
    message_standard     varchar(20)   NOT NULL,
    supported_currencies varchar(100)  NOT NULL DEFAULT 'AZN',
    is_24x7              boolean       NOT NULL DEFAULT false,
    operating_hours_start time,
    operating_hours_end   time,
    cutoff_time          time,
    min_amount           numeric(19,4),
    max_amount           numeric(19,4),
    return_window_days   smallint,
    calendar_code        varchar(20),
    rail_status          varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_payment_rail PRIMARY KEY (payment_rail_id),
    CONSTRAINT uq_payment_rail_code UNIQUE (rail_code),
    CONSTRAINT ck_payment_rail_code       CHECK (rail_code ~ '^[A-Z0-9_]+$'),
    CONSTRAINT ck_payment_rail_settlement CHECK (settlement_model IN ('RTGS', 'DEFERRED_NET', 'INSTANT', 'CORRESPONDENT', 'BOOK_TRANSFER', 'CARD_SCHEME')),
    CONSTRAINT ck_payment_rail_standard   CHECK (message_standard IN ('ISO20022', 'SWIFT_MT', 'PROPRIETARY', 'INTERNAL')),
    CONSTRAINT ck_payment_rail_status     CHECK (rail_status IN ('ACTIVE', 'SUSPENDED', 'RETIRED'))
);
COMMENT ON TABLE  core.payment_rail IS 'Payment systems / rails the bank is connected to: AZIPS (CBAR RTGS), XOHKS (CBAR low-value clearing), IPS (CBAR instant payments), SWIFT (correspondent banking), INTERNAL (book transfer), card schemes. Feeds MVM payment.payment_channel.';
COMMENT ON COLUMN core.payment_rail.calendar_code IS '-> mdm_db.holiday_calendar.calendar_code';

CREATE TABLE core.correspondent_account (
    correspondent_account_id bigint GENERATED ALWAYS AS IDENTITY,
    account_ref          varchar(20)   NOT NULL,
    relationship_type    varchar(20)   NOT NULL,
    counterparty_bank_code varchar(6),
    counterparty_swift_bic varchar(11),
    counterparty_name    varchar(200)  NOT NULL,
    account_number       varchar(34)   NOT NULL,
    currency_code        char(3)       NOT NULL,
    payment_rail_id      bigint,
    daily_limit_amount   numeric(19,4),
    cutoff_time          time,
    gl_code              varchar(20),
    opened_on            date          NOT NULL,
    closed_on            date,
    account_status       varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_correspondent_account PRIMARY KEY (correspondent_account_id),
    CONSTRAINT uq_correspondent_account_ref UNIQUE (account_ref),
    CONSTRAINT fk_correspondent_account__rail FOREIGN KEY (payment_rail_id) REFERENCES core.payment_rail (payment_rail_id),
    CONSTRAINT ck_correspondent_account_type   CHECK (relationship_type IN ('NOSTRO', 'VOSTRO', 'CBAR_SETTLEMENT', 'SCHEME_SETTLEMENT')),
    CONSTRAINT ck_correspondent_account_bank   CHECK (counterparty_bank_code IS NOT NULL OR counterparty_swift_bic IS NOT NULL),
    CONSTRAINT ck_correspondent_account_status CHECK (account_status IN ('ACTIVE', 'SUSPENDED', 'CLOSED'))
);
COMMENT ON TABLE core.correspondent_account IS 'Nostro / vostro accounts with correspondent banks, the bank''s settlement account at CBAR and card-scheme settlement accounts. Feeds MVM payment.correspondent_bank (with mdm_db.bank_directory).';

CREATE TABLE core.routing_rule (
    routing_rule_id          bigint GENERATED ALWAYS AS IDENTITY,
    rule_code                varchar(30)   NOT NULL,
    rule_name                varchar(150)  NOT NULL,
    priority_rank            smallint      NOT NULL,
    payment_type             varchar(30),
    currency_code            char(3),
    min_amount               numeric(19,4),
    max_amount               numeric(19,4),
    is_urgent                boolean,
    destination_country_code char(3),
    destination_bank_code    varchar(11),
    target_payment_rail_id   bigint        NOT NULL,
    correspondent_account_id bigint,
    fallback_routing_rule_id bigint,
    valid_from               date          NOT NULL DEFAULT current_date,
    valid_to                 date,
    rule_status              varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_routing_rule PRIMARY KEY (routing_rule_id),
    CONSTRAINT uq_routing_rule_code UNIQUE (rule_code),
    CONSTRAINT fk_routing_rule__type     FOREIGN KEY (payment_type)             REFERENCES core.lkp_payment_type (code),
    CONSTRAINT fk_routing_rule__rail     FOREIGN KEY (target_payment_rail_id)   REFERENCES core.payment_rail (payment_rail_id),
    CONSTRAINT fk_routing_rule__corr     FOREIGN KEY (correspondent_account_id) REFERENCES core.correspondent_account (correspondent_account_id),
    CONSTRAINT fk_routing_rule__fallback FOREIGN KEY (fallback_routing_rule_id) REFERENCES core.routing_rule (routing_rule_id),
    CONSTRAINT ck_routing_rule_amounts CHECK (max_amount IS NULL OR min_amount IS NULL OR max_amount >= min_amount),
    CONSTRAINT ck_routing_rule_status  CHECK (rule_status IN ('DRAFT', 'ACTIVE', 'SUSPENDED', 'RETIRED'))
);
COMMENT ON TABLE core.routing_rule IS 'Rules choosing the rail / correspondent for an outgoing payment (e.g. AZN urgent or above threshold -> AZIPS, AZN normal -> XOHKS, 24x7 small -> IPS, FX -> SWIFT via nostro). Feeds MVM payment.routing.';

/* =====================================================================================
   BENEFICIARIES & ALIASES
   ===================================================================================== */
CREATE TABLE core.beneficiary (
    beneficiary_id      bigint GENERATED ALWAYS AS IDENTITY,
    beneficiary_ref     varchar(20)   NOT NULL,
    owner_cif_no        varchar(10)   NOT NULL,
    nickname            varchar(100),
    beneficiary_type    varchar(20)   NOT NULL,
    beneficiary_name    varchar(300)  NOT NULL,
    iban                varchar(34),
    account_number      varchar(34),
    card_token          varchar(64),
    bank_code           varchar(6),
    swift_bic           varchar(11),
    bank_name           varchar(200),
    country_code        char(3)       NOT NULL DEFAULT 'AZE',
    tax_id              varchar(10),
    address_line        varchar(300),
    city                varchar(100),
    beneficiary_status  varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    verified_at         timestamptz,
    last_used_at        timestamptz,
    CONSTRAINT pk_beneficiary PRIMARY KEY (beneficiary_id),
    CONSTRAINT uq_beneficiary_ref UNIQUE (beneficiary_ref),
    CONSTRAINT ck_beneficiary_cif    CHECK (owner_cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_beneficiary_type   CHECK (beneficiary_type IN ('INDIVIDUAL', 'LEGAL_ENTITY', 'BUDGET_ORGANISATION', 'FINANCIAL_INSTITUTION')),
    CONSTRAINT ck_beneficiary_iban   CHECK (iban ~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$'),
    CONSTRAINT ck_beneficiary_target CHECK (iban IS NOT NULL OR account_number IS NOT NULL OR card_token IS NOT NULL),
    CONSTRAINT ck_beneficiary_tax_id CHECK (tax_id ~ '^([0-9]{10}|[0-9A-Z]{7})$'),
    CONSTRAINT ck_beneficiary_status CHECK (beneficiary_status IN ('PENDING_VERIFICATION', 'ACTIVE', 'BLOCKED', 'INACTIVE'))
);
COMMENT ON TABLE  core.beneficiary IS 'Payee templates saved by customers in digital / branch channels. Feeds MVM payment.beneficiary.';
COMMENT ON COLUMN core.beneficiary.tax_id IS 'Payee VÖEN (10 digits) or FİN (7 characters) - required for budget payments and many domestic transfers.';

CREATE TABLE core.ips_proxy (
    ips_proxy_id     bigint GENERATED ALWAYS AS IDENTITY,
    alias_type       varchar(20)   NOT NULL,
    alias_value      varchar(100)  NOT NULL,
    cif_no           varchar(10)   NOT NULL,
    iban             char(28)      NOT NULL,
    is_default       boolean       NOT NULL DEFAULT true,
    registered_at    timestamptz   NOT NULL DEFAULT now(),
    deregistered_at  timestamptz,
    proxy_status     varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_ips_proxy PRIMARY KEY (ips_proxy_id),
    CONSTRAINT ck_ips_proxy_type   CHECK (alias_type IN ('MOBILE', 'FIN', 'VOEN', 'EMAIL', 'ALIAS')),
    CONSTRAINT ck_ips_proxy_mobile CHECK (alias_type <> 'MOBILE' OR alias_value ~ '^\+994[0-9]{9}$'),
    CONSTRAINT ck_ips_proxy_iban   CHECK (iban ~ '^AZ[0-9]{2}[A-Z]{4}[A-Z0-9]{20}$'),
    CONSTRAINT ck_ips_proxy_status CHECK (proxy_status IN ('PENDING', 'ACTIVE', 'SUSPENDED', 'DEREGISTERED'))
);
COMMENT ON TABLE  core.ips_proxy IS 'Aliases (mobile number, FİN, VÖEN, ...) registered by the bank''s customers in the CBAR Instant Payment System directory, mapped to an account IBAN. Alias types are configurable - confirm the IPS rulebook in force.';

/* =====================================================================================
   FX
   ===================================================================================== */
CREATE TABLE core.fx_conversion (
    fx_conversion_id   bigint GENERATED ALWAYS AS IDENTITY,
    deal_ref           varchar(20)   NOT NULL,
    cif_no             varchar(10)   NOT NULL,
    sell_account_no    varchar(20),
    buy_account_no     varchar(20),
    sell_currency_code char(3)       NOT NULL,
    buy_currency_code  char(3)       NOT NULL,
    sell_amount        numeric(19,4) NOT NULL,
    buy_amount         numeric(19,4) NOT NULL,
    deal_rate          numeric(19,8) NOT NULL,
    rate_type          varchar(30)   NOT NULL,
    cbar_rate          numeric(19,8),
    margin_bps         integer,
    is_cash            boolean       NOT NULL DEFAULT false,
    trade_at           timestamptz   NOT NULL DEFAULT now(),
    value_date         date          NOT NULL,
    channel_code       varchar(20),
    branch_code        varchar(10),
    deal_status        varchar(20)   NOT NULL DEFAULT 'BOOKED',
    CONSTRAINT pk_fx_conversion PRIMARY KEY (fx_conversion_id),
    CONSTRAINT uq_fx_conversion_ref UNIQUE (deal_ref),
    CONSTRAINT ck_fx_conversion_cif     CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_fx_conversion_ccy     CHECK (sell_currency_code <> buy_currency_code),
    CONSTRAINT ck_fx_conversion_amounts CHECK (sell_amount > 0 AND buy_amount > 0 AND deal_rate > 0),
    CONSTRAINT ck_fx_conversion_status  CHECK (deal_status IN ('QUOTED', 'BOOKED', 'SETTLED', 'CANCELLED', 'FAILED'))
);
COMMENT ON TABLE  core.fx_conversion IS 'Retail currency-conversion deals (account-to-account or cash exchange) at the bank''s buy / sell rate. Feeds MVM payment.fx_transaction.';
COMMENT ON COLUMN core.fx_conversion.rate_type IS '-> mdm_db.lkp_rate_type.code (CASH_BUY, NONCASH_SELL, ...).';
COMMENT ON COLUMN core.fx_conversion.cbar_rate IS 'CBAR official rate of the day, for reporting.';

/* =====================================================================================
   PAYMENT ORDERS
   ===================================================================================== */
CREATE TABLE core.payment_order (
    payment_order_id         bigint GENERATED ALWAYS AS IDENTITY,
    payment_order_ref        varchar(35)   NOT NULL,
    payment_type             varchar(30)   NOT NULL,
    payment_rail_id          bigint,
    direction                varchar(10)   NOT NULL,
    payment_status           varchar(30)   NOT NULL DEFAULT 'RECEIVED',
    status_reason            varchar(300),
    cif_no                   varchar(10),
    debtor_name              varchar(300)  NOT NULL,
    debtor_iban              varchar(34),
    debtor_account_no        varchar(34),
    debtor_bank_code         varchar(11),
    debtor_tax_id            varchar(10),
    creditor_name            varchar(300)  NOT NULL,
    creditor_iban            varchar(34),
    creditor_account_no      varchar(34),
    creditor_bank_code       varchar(11),
    creditor_country_code    char(3)       NOT NULL DEFAULT 'AZE',
    creditor_tax_id          varchar(10),
    beneficiary_id           bigint,
    amount                   numeric(19,4) NOT NULL,
    currency_code            char(3)       NOT NULL,
    amount_azn               numeric(19,4),
    charge_bearer            varchar(3)    NOT NULL DEFAULT 'OUR',
    fee_amount               numeric(19,4) NOT NULL DEFAULT 0,
    fee_currency_code        char(3),
    fx_conversion_id         bigint,
    requested_execution_date date          NOT NULL DEFAULT current_date,
    value_date               date,
    payment_purpose          varchar(350)  NOT NULL,
    purpose_code             varchar(4),
    budget_classification_code varchar(20),
    budget_level_code        varchar(20),
    priority                 varchar(10)   NOT NULL DEFAULT 'NORMAL',
    uetr                     uuid,
    end_to_end_id            varchar(35),
    channel_code             varchar(20)   NOT NULL,
    branch_code              varchar(10),
    session_ref              varchar(64),
    standing_order_no        varchar(20),
    loan_account_no          varchar(20),
    screening_status         varchar(20)   NOT NULL DEFAULT 'NOT_SCREENED',
    is_fms_reportable        boolean       NOT NULL DEFAULT false,
    approved_by              varchar(100),
    approved_at              timestamptz,
    sent_at                  timestamptz,
    settled_at               timestamptz,
    completed_at             timestamptz,
    cbs_transaction_ref      varchar(35),
    CONSTRAINT pk_payment_order PRIMARY KEY (payment_order_id),
    CONSTRAINT uq_payment_order_ref UNIQUE (payment_order_ref),
    CONSTRAINT fk_payment_order__type        FOREIGN KEY (payment_type)     REFERENCES core.lkp_payment_type (code),
    CONSTRAINT fk_payment_order__status      FOREIGN KEY (payment_status)   REFERENCES core.lkp_payment_status (code),
    CONSTRAINT fk_payment_order__rail        FOREIGN KEY (payment_rail_id)  REFERENCES core.payment_rail (payment_rail_id),
    CONSTRAINT fk_payment_order__beneficiary FOREIGN KEY (beneficiary_id)   REFERENCES core.beneficiary (beneficiary_id),
    CONSTRAINT fk_payment_order__fx          FOREIGN KEY (fx_conversion_id) REFERENCES core.fx_conversion (fx_conversion_id),
    CONSTRAINT ck_payment_order_direction CHECK (direction IN ('OUTGOING', 'INCOMING', 'INTERNAL')),
    CONSTRAINT ck_payment_order_amount    CHECK (amount > 0 AND fee_amount >= 0),
    CONSTRAINT ck_payment_order_bearer    CHECK (charge_bearer IN ('OUR', 'BEN', 'SHA')),
    CONSTRAINT ck_payment_order_priority  CHECK (priority IN ('NORMAL', 'URGENT')),
    CONSTRAINT ck_payment_order_debtor    CHECK (debtor_iban IS NOT NULL OR debtor_account_no IS NOT NULL),
    CONSTRAINT ck_payment_order_creditor  CHECK (creditor_iban IS NOT NULL OR creditor_account_no IS NOT NULL),
    CONSTRAINT ck_payment_order_d_iban    CHECK (debtor_iban ~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$'),
    CONSTRAINT ck_payment_order_c_iban    CHECK (creditor_iban ~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$'),
    CONSTRAINT ck_payment_order_d_tax     CHECK (debtor_tax_id ~ '^([0-9]{10}|[0-9A-Z]{7})$'),
    CONSTRAINT ck_payment_order_c_tax     CHECK (creditor_tax_id ~ '^([0-9]{10}|[0-9A-Z]{7})$'),
    CONSTRAINT ck_payment_order_budget    CHECK (payment_type <> 'BUDGET_PAYMENT' OR (budget_classification_code IS NOT NULL AND budget_level_code IS NOT NULL)),
    CONSTRAINT ck_payment_order_screening CHECK (screening_status IN ('NOT_SCREENED', 'NOT_REQUIRED', 'PENDING', 'CLEARED', 'HIT', 'BLOCKED')),
    CONSTRAINT ck_payment_order_cif       CHECK (cif_no ~ '^[0-9]{10}$')
);
COMMENT ON TABLE  core.payment_order IS 'Customer and bank payment orders, outgoing / incoming / internal, across all rails. One row per payment; lifecycle in payment_status_event, interbank messages in payment_message. Cross-system key = payment_order_ref. Feeds MVM payment.instruction and payment.payment_transaction.';
COMMENT ON COLUMN core.payment_order.payment_purpose IS 'Mandatory free-text purpose of payment (ödənişin təyinatı).';
COMMENT ON COLUMN core.payment_order.budget_classification_code IS 'Budget classification code required on payments to the state budget (treasury).';
COMMENT ON COLUMN core.payment_order.budget_level_code IS 'Budget level code required on payments to the state budget (treasury).';
COMMENT ON COLUMN core.payment_order.is_fms_reportable IS 'Payment meets a mandatory reporting threshold / criterion of the Financial Monitoring Service.';
COMMENT ON COLUMN core.payment_order.uetr IS 'SWIFT gpi Unique End-to-end Transaction Reference (international payments).';
COMMENT ON COLUMN core.payment_order.cbs_transaction_ref IS 'Posting in the core banking system (-> cbs_db.account_transaction.transaction_ref).';

CREATE TABLE core.payment_status_event (
    payment_status_event_id bigint GENERATED ALWAYS AS IDENTITY,
    payment_order_id   bigint        NOT NULL,
    previous_status    varchar(30),
    new_status         varchar(30)   NOT NULL,
    changed_at         timestamptz   NOT NULL DEFAULT now(),
    changed_by         varchar(100),
    change_reason      varchar(300),
    event_type         varchar(30)   NOT NULL DEFAULT 'STATUS_CHANGE',
    exception_type     varchar(30),
    assigned_queue     varchar(50),
    source_module      varchar(50),
    CONSTRAINT pk_payment_status_event PRIMARY KEY (payment_status_event_id),
    CONSTRAINT fk_payment_status_event__order FOREIGN KEY (payment_order_id) REFERENCES core.payment_order (payment_order_id),
    CONSTRAINT ck_payment_status_event_type CHECK (event_type IN ('STATUS_CHANGE', 'EXCEPTION', 'MANUAL_INTERVENTION', 'RETRY', 'RESOLUTION')),
    CONSTRAINT ck_payment_status_event_exc  CHECK (exception_type IN ('FORMAT_ERROR', 'SCREENING_HIT', 'DUPLICATE', 'ROUTING_FAILURE', 'INSUFFICIENT_FUNDS', 'BENEFICIARY_MISMATCH', 'CUTOFF_MISSED', 'TECHNICAL'))
);
COMMENT ON TABLE core.payment_status_event IS 'Status history of payment orders (status changes written by trigger; exceptions / manual interventions written by the application). Feeds MVM payment.status_event.';

CREATE TABLE core.clearing_batch (
    clearing_batch_id   bigint GENERATED ALWAYS AS IDENTITY,
    batch_ref           varchar(35)   NOT NULL,
    payment_rail_id     bigint        NOT NULL,
    direction           varchar(10)   NOT NULL,
    business_date       date          NOT NULL,
    cycle_no            smallint      NOT NULL DEFAULT 1,
    currency_code       char(3)       NOT NULL DEFAULT 'AZN',
    item_count          integer       NOT NULL DEFAULT 0,
    total_amount        numeric(19,4) NOT NULL DEFAULT 0,
    net_position_amount numeric(19,4),
    submitted_at        timestamptz,
    settled_at          timestamptz,
    batch_status        varchar(20)   NOT NULL DEFAULT 'OPEN',
    CONSTRAINT pk_clearing_batch PRIMARY KEY (clearing_batch_id),
    CONSTRAINT uq_clearing_batch_ref UNIQUE (batch_ref),
    CONSTRAINT fk_clearing_batch__rail FOREIGN KEY (payment_rail_id) REFERENCES core.payment_rail (payment_rail_id),
    CONSTRAINT ck_clearing_batch_direction CHECK (direction IN ('OUTBOUND', 'INBOUND')),
    CONSTRAINT ck_clearing_batch_status    CHECK (batch_status IN ('OPEN', 'SUBMITTED', 'ACCEPTED', 'PARTIALLY_REJECTED', 'REJECTED', 'SETTLED'))
);
COMMENT ON TABLE  core.clearing_batch IS 'Clearing sessions / files exchanged with a clearing system (e.g. XÖHKS clearing cycles, card-scheme settlement files).';
COMMENT ON COLUMN core.clearing_batch.net_position_amount IS 'Net multilateral position of the bank for the cycle (positive = net receiver).';

CREATE TABLE core.payment_message (
    payment_message_id bigint GENERATED ALWAYS AS IDENTITY,
    message_ref        varchar(35)   NOT NULL,
    payment_order_id   bigint        NOT NULL,
    payment_rail_id    bigint        NOT NULL,
    clearing_batch_id  bigint,
    message_standard   varchar(20)   NOT NULL,
    message_type       varchar(20)   NOT NULL,
    direction          varchar(10)   NOT NULL,
    related_message_ref varchar(35),
    clearing_reference varchar(50),
    sent_at            timestamptz,
    received_at        timestamptz,
    message_status     varchar(20)   NOT NULL DEFAULT 'CREATED',
    error_code         varchar(20),
    error_text         varchar(500),
    payload_uri        varchar(500),
    CONSTRAINT pk_payment_message PRIMARY KEY (payment_message_id),
    CONSTRAINT uq_payment_message_ref UNIQUE (message_ref, direction),
    CONSTRAINT fk_payment_message__order FOREIGN KEY (payment_order_id)  REFERENCES core.payment_order (payment_order_id),
    CONSTRAINT fk_payment_message__rail  FOREIGN KEY (payment_rail_id)   REFERENCES core.payment_rail (payment_rail_id),
    CONSTRAINT fk_payment_message__batch FOREIGN KEY (clearing_batch_id) REFERENCES core.clearing_batch (clearing_batch_id),
    CONSTRAINT ck_payment_message_std    CHECK (message_standard IN ('ISO20022', 'SWIFT_MT', 'PROPRIETARY')),
    CONSTRAINT ck_payment_message_dir    CHECK (direction IN ('OUTBOUND', 'INBOUND')),
    CONSTRAINT ck_payment_message_status CHECK (message_status IN ('CREATED', 'SENT', 'ACKNOWLEDGED', 'NEGATIVE_ACK', 'RECEIVED', 'PROCESSED', 'FAILED'))
);
COMMENT ON TABLE  core.payment_message IS 'Interbank messages exchanged for a payment (pacs.008 / pacs.002 / pacs.004 / camt.056, MT103 / MT202 ...). Raw payload archived at payload_uri. Feeds MVM payment.instruction (clearing_system_reference, swift_message_type).';

CREATE TABLE core.clearing_record (
    clearing_record_id   bigint GENERATED ALWAYS AS IDENTITY,
    clearing_batch_id    bigint        NOT NULL,
    payment_order_id     bigint        NOT NULL,
    payment_message_id   bigint,
    clearing_ref         varchar(50)   NOT NULL,
    participant_bank_code varchar(11)  NOT NULL,
    counterparty_bank_code varchar(11) NOT NULL,
    amount               numeric(19,4) NOT NULL,
    currency_code        char(3)       NOT NULL,
    clearing_status      varchar(20)   NOT NULL DEFAULT 'SUBMITTED',
    settlement_date      date,
    rejection_code       varchar(4),
    CONSTRAINT pk_clearing_record PRIMARY KEY (clearing_record_id),
    CONSTRAINT uq_clearing_record UNIQUE (clearing_batch_id, clearing_ref),
    CONSTRAINT fk_clearing_record__batch   FOREIGN KEY (clearing_batch_id)  REFERENCES core.clearing_batch (clearing_batch_id),
    CONSTRAINT fk_clearing_record__order   FOREIGN KEY (payment_order_id)   REFERENCES core.payment_order (payment_order_id),
    CONSTRAINT fk_clearing_record__message FOREIGN KEY (payment_message_id) REFERENCES core.payment_message (payment_message_id),
    CONSTRAINT fk_clearing_record__reject  FOREIGN KEY (rejection_code)     REFERENCES core.lkp_return_reason (code),
    CONSTRAINT ck_clearing_record_status CHECK (clearing_status IN ('SUBMITTED', 'ACCEPTED', 'REJECTED', 'SETTLED', 'FAILED'))
);
COMMENT ON TABLE core.clearing_record IS 'Each payment item within a clearing batch and its clearing / settlement outcome. Feeds MVM payment.clearing_record.';

CREATE TABLE core.payment_return (
    payment_return_id         bigint GENERATED ALWAYS AS IDENTITY,
    return_ref                varchar(35)   NOT NULL,
    original_payment_order_id bigint        NOT NULL,
    return_payment_order_id   bigint,
    return_direction          varchar(10)   NOT NULL,
    return_reason_code        varchar(4)    NOT NULL,
    reason_text               varchar(300),
    amount                    numeric(19,4) NOT NULL,
    currency_code             char(3)       NOT NULL,
    fee_amount                numeric(19,4) NOT NULL DEFAULT 0,
    initiated_at              timestamptz   NOT NULL DEFAULT now(),
    completed_at              timestamptz,
    return_status             varchar(20)   NOT NULL DEFAULT 'INITIATED',
    CONSTRAINT pk_payment_return PRIMARY KEY (payment_return_id),
    CONSTRAINT uq_payment_return_ref UNIQUE (return_ref),
    CONSTRAINT fk_payment_return__original FOREIGN KEY (original_payment_order_id) REFERENCES core.payment_order (payment_order_id),
    CONSTRAINT fk_payment_return__return   FOREIGN KEY (return_payment_order_id)   REFERENCES core.payment_order (payment_order_id),
    CONSTRAINT fk_payment_return__reason   FOREIGN KEY (return_reason_code)        REFERENCES core.lkp_return_reason (code),
    CONSTRAINT ck_payment_return_direction CHECK (return_direction IN ('INBOUND', 'OUTBOUND')),
    CONSTRAINT ck_payment_return_amount    CHECK (amount > 0),
    CONSTRAINT ck_payment_return_status    CHECK (return_status IN ('INITIATED', 'SENT', 'COMPLETED', 'REJECTED', 'CANCELLED'))
);
COMMENT ON TABLE core.payment_return IS 'Returns of previously settled payments (we return an incoming payment, or a payment we sent comes back). Feeds MVM payment.return.';

CREATE TABLE core.sanction_screening_result (
    sanction_screening_result_id bigint GENERATED ALWAYS AS IDENTITY,
    screening_ref        varchar(30)   NOT NULL,
    payment_order_id     bigint        NOT NULL,
    screened_at          timestamptz   NOT NULL DEFAULT now(),
    screened_party_role  varchar(20)   NOT NULL,
    screened_value       varchar(300)  NOT NULL,
    screening_list       varchar(30)   NOT NULL,
    list_version         varchar(50),
    match_status         varchar(20)   NOT NULL,
    match_score          numeric(5,2),
    matched_entry_name   varchar(300),
    decision             varchar(20),
    false_positive_reason varchar(30),
    decided_by           varchar(100),
    decided_at           timestamptz,
    CONSTRAINT pk_sanction_screening_result PRIMARY KEY (sanction_screening_result_id),
    CONSTRAINT uq_sanction_screening_result_ref UNIQUE (screening_ref),
    CONSTRAINT fk_sanction_screening_result__order FOREIGN KEY (payment_order_id) REFERENCES core.payment_order (payment_order_id),
    CONSTRAINT ck_sanction_screening_result_role  CHECK (screened_party_role IN ('DEBTOR', 'CREDITOR', 'DEBTOR_BANK', 'CREDITOR_BANK', 'INTERMEDIARY_BANK', 'PURPOSE_TEXT')),
    CONSTRAINT ck_sanction_screening_result_list  CHECK (screening_list IN ('UN_CONSOLIDATED', 'AZ_DOMESTIC', 'EU_CONSOLIDATED', 'OFAC_SDN', 'UK_HMT', 'INTERNAL')),
    CONSTRAINT ck_sanction_screening_result_match CHECK (match_status IN ('NO_MATCH', 'POTENTIAL_MATCH', 'CONFIRMED_MATCH', 'FALSE_POSITIVE')),
    CONSTRAINT ck_sanction_screening_result_dec   CHECK (decision IN ('PASS', 'HOLD', 'BLOCK', 'ESCALATE')),
    CONSTRAINT ck_sanction_screening_result_fp    CHECK (false_positive_reason IN ('COMMON_NAME', 'DIFFERENT_DOB', 'DIFFERENT_COUNTRY', 'DIFFERENT_IDENTIFIER', 'WHITELISTED', 'OTHER'))
);
COMMENT ON TABLE core.sanction_screening_result IS 'Transaction screening results (one row per party / list hit evaluated) for payment orders. Feeds MVM payment.sanction_screening.';

/* =====================================================================================
   CARDS - ISSUING
   ===================================================================================== */
CREATE TABLE core.card_product (
    card_product_id    bigint GENERATED ALWAYS AS IDENTITY,
    card_product_code  varchar(20)   NOT NULL,
    product_type_code  varchar(30)   NOT NULL,
    card_product_name  varchar(150)  NOT NULL,
    card_scheme        varchar(20)   NOT NULL,
    card_type          varchar(10)   NOT NULL,
    card_tier          varchar(20)   NOT NULL,
    bin                varchar(8)    NOT NULL,
    currency_code      char(3)       NOT NULL DEFAULT 'AZN',
    validity_months    smallint      NOT NULL DEFAULT 36,
    annual_fee_amount  numeric(19,4) NOT NULL DEFAULT 0,
    is_virtual_available boolean     NOT NULL DEFAULT true,
    is_salary_card     boolean       NOT NULL DEFAULT false,
    product_status     varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_card_product PRIMARY KEY (card_product_id),
    CONSTRAINT uq_card_product_code UNIQUE (card_product_code),
    CONSTRAINT fk_card_product__scheme FOREIGN KEY (card_scheme) REFERENCES core.lkp_card_scheme (code),
    CONSTRAINT ck_card_product_type   CHECK (card_type IN ('DEBIT', 'CREDIT', 'PREPAID')),
    CONSTRAINT ck_card_product_tier   CHECK (card_tier IN ('CLASSIC', 'GOLD', 'PLATINUM', 'SIGNATURE', 'INFINITE', 'BUSINESS', 'VIRTUAL')),
    CONSTRAINT ck_card_product_bin    CHECK (bin ~ '^[0-9]{6,8}$'),
    CONSTRAINT ck_card_product_status CHECK (product_status IN ('ACTIVE', 'SUSPENDED', 'WITHDRAWN'))
);
COMMENT ON TABLE core.card_product IS 'Card products issued by the bank (scheme, type, tier, BIN). product_type_code -> mdm_db.product_type. Feeds MVM reference.product_type and payment.card.';

CREATE TABLE core.card (
    card_id              bigint GENERATED ALWAYS AS IDENTITY,
    card_token           varchar(64)   NOT NULL,
    masked_pan           varchar(19)   NOT NULL,
    pan_hash             char(64)      NOT NULL,
    card_product_id      bigint        NOT NULL,
    cif_no               varchar(10)   NOT NULL,
    account_no           varchar(20)   NOT NULL,
    card_role            varchar(15)   NOT NULL DEFAULT 'PRIMARY',
    parent_card_id       bigint,
    replaced_card_id     bigint,
    embossed_name        varchar(26)   NOT NULL,
    card_status          varchar(20)   NOT NULL DEFAULT 'ORDERED',
    status_reason        varchar(300),
    is_virtual           boolean       NOT NULL DEFAULT false,
    is_contactless       boolean       NOT NULL DEFAULT true,
    ecommerce_enabled    boolean       NOT NULL DEFAULT true,
    international_enabled boolean      NOT NULL DEFAULT true,
    atm_enabled          boolean       NOT NULL DEFAULT true,
    daily_purchase_limit numeric(19,4),
    daily_cash_limit     numeric(19,4),
    is_wallet_tokenised  boolean       NOT NULL DEFAULT false,
    issued_on            date,
    activated_at         timestamptz,
    expiry_date          date          NOT NULL,
    closed_on            date,
    delivery_method      varchar(20)   NOT NULL DEFAULT 'BRANCH',
    delivery_branch_code varchar(10),
    onboarding_case_no   varchar(20),
    CONSTRAINT pk_card PRIMARY KEY (card_id),
    CONSTRAINT uq_card_token UNIQUE (card_token),
    CONSTRAINT fk_card__product  FOREIGN KEY (card_product_id)  REFERENCES core.card_product (card_product_id),
    CONSTRAINT fk_card__status   FOREIGN KEY (card_status)      REFERENCES core.lkp_card_status (code),
    CONSTRAINT fk_card__parent   FOREIGN KEY (parent_card_id)   REFERENCES core.card (card_id),
    CONSTRAINT fk_card__replaced FOREIGN KEY (replaced_card_id) REFERENCES core.card (card_id),
    CONSTRAINT ck_card_masked_pan CHECK (masked_pan ~ '^[0-9]{6}[*]{2,9}[0-9]{4}$'),
    CONSTRAINT ck_card_pan_hash   CHECK (pan_hash ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_card_cif        CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_card_role       CHECK (card_role IN ('PRIMARY', 'SUPPLEMENTARY')),
    CONSTRAINT ck_card_supp       CHECK (card_role = 'PRIMARY' OR parent_card_id IS NOT NULL),
    CONSTRAINT ck_card_delivery   CHECK (delivery_method IN ('BRANCH', 'COURIER', 'DIGITAL_ONLY'))
);
COMMENT ON TABLE  core.card IS 'Issued payment cards. PCI DSS: the clear PAN is never stored - only a vault token, masked PAN and keyed hash (HMAC-SHA-256) for matching. Cross-system key = card_token. Feeds MVM payment.card.';
COMMENT ON COLUMN core.card.account_no IS 'Linked card / current account (-> cbs_db.account.account_no).';
COMMENT ON COLUMN core.card.pan_hash   IS 'Keyed hash of the PAN (HMAC with a key held in the HSM), used to match scheme files without exposing the PAN.';

CREATE TABLE core.card_status_history (
    card_status_history_id bigint GENERATED ALWAYS AS IDENTITY,
    card_id         bigint       NOT NULL,
    previous_status varchar(30),
    new_status      varchar(30)  NOT NULL,
    changed_at      timestamptz  NOT NULL DEFAULT now(),
    changed_by      varchar(100),
    change_reason   varchar(300),
    CONSTRAINT pk_card_status_history PRIMARY KEY (card_status_history_id),
    CONSTRAINT fk_card_status_history__card FOREIGN KEY (card_id) REFERENCES core.card (card_id)
);
COMMENT ON TABLE core.card_status_history IS 'Trigger-maintained history of card status changes (activation, blocks, replacement).';

/* =====================================================================================
   CARDS - ACQUIRING
   ===================================================================================== */
CREATE TABLE core.merchant (
    merchant_id         bigint GENERATED ALWAYS AS IDENTITY,
    merchant_code       varchar(15)   NOT NULL,
    cif_no              varchar(10)   NOT NULL,
    legal_name          varchar(300)  NOT NULL,
    trading_name        varchar(100)  NOT NULL,
    voen                char(10),
    mcc                 char(4)       NOT NULL,
    address_line        varchar(300),
    city                varchar(100),
    region_code         varchar(10),
    country_code        char(3)       NOT NULL DEFAULT 'AZE',
    settlement_iban     char(28)      NOT NULL,
    msc_rate_percent    numeric(9,6),
    risk_level          varchar(20)   NOT NULL DEFAULT 'LOW',
    onboarded_on        date          NOT NULL,
    terminated_on       date,
    merchant_status     varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_merchant PRIMARY KEY (merchant_id),
    CONSTRAINT uq_merchant_code UNIQUE (merchant_code),
    CONSTRAINT ck_merchant_cif    CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_merchant_voen   CHECK (voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_merchant_mcc    CHECK (mcc ~ '^[0-9]{4}$'),
    CONSTRAINT ck_merchant_iban   CHECK (settlement_iban ~ '^AZ[0-9]{2}[A-Z]{4}[A-Z0-9]{20}$'),
    CONSTRAINT ck_merchant_risk   CHECK (risk_level IN ('LOW', 'MEDIUM', 'HIGH', 'VERY_HIGH')),
    CONSTRAINT ck_merchant_status CHECK (merchant_status IN ('PENDING', 'ACTIVE', 'SUSPENDED', 'TERMINATED'))
);
COMMENT ON TABLE  core.merchant IS 'Merchants acquired by the bank (POS / e-commerce acceptance). The merchant is also a CBS customer (cif_no). Feeds MVM payment.merchant.';
COMMENT ON COLUMN core.merchant.msc_rate_percent IS 'Merchant service charge (acquiring commission) in percent.';

CREATE TABLE core.pos_terminal (
    pos_terminal_id   bigint GENERATED ALWAYS AS IDENTITY,
    terminal_code     varchar(8)    NOT NULL,
    merchant_id       bigint        NOT NULL,
    terminal_type     varchar(20)   NOT NULL,
    serial_number     varchar(50),
    address_line      varchar(300),
    latitude          numeric(9,6),
    longitude         numeric(9,6),
    installed_on      date,
    removed_on        date,
    terminal_status   varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_pos_terminal PRIMARY KEY (pos_terminal_id),
    CONSTRAINT uq_pos_terminal_code UNIQUE (terminal_code),
    CONSTRAINT fk_pos_terminal__merchant FOREIGN KEY (merchant_id) REFERENCES core.merchant (merchant_id),
    CONSTRAINT ck_pos_terminal_type   CHECK (terminal_type IN ('POS', 'MPOS', 'SOFTPOS', 'ECOM_GATEWAY', 'QR')),
    CONSTRAINT ck_pos_terminal_status CHECK (terminal_status IN ('PENDING', 'ACTIVE', 'SUSPENDED', 'REMOVED'))
);
COMMENT ON TABLE core.pos_terminal IS 'Acceptance terminals (TID) installed at acquired merchants.';

/* =====================================================================================
   CARD TRANSACTIONS (issuing + acquiring view)
   ===================================================================================== */
CREATE TABLE core.card_transaction (
    card_transaction_id      bigint GENERATED ALWAYS AS IDENTITY,
    transaction_at           timestamptz   NOT NULL,
    card_transaction_ref     varchar(35)   NOT NULL,
    card_id                  bigint,
    card_token               varchar(64),
    role                     varchar(10)   NOT NULL DEFAULT 'ISSUER',
    transaction_type         varchar(20)   NOT NULL,
    transaction_amount       numeric(19,4) NOT NULL,
    transaction_currency_code char(3)      NOT NULL,
    billing_amount           numeric(19,4),
    billing_currency_code    char(3),
    fx_rate                  numeric(19,8),
    mcc                      char(4),
    merchant_id              bigint,
    pos_terminal_id          bigint,
    merchant_name_location   varchar(100),
    merchant_country_code    char(3),
    acquirer_id              varchar(11),
    atm_code                 varchar(16),
    pos_entry_mode           varchar(20),
    is_card_present          boolean       NOT NULL DEFAULT true,
    is_ecommerce             boolean       NOT NULL DEFAULT false,
    three_ds_result          varchar(20),
    authorisation_code       varchar(6),
    rrn                      varchar(12),
    response_code            char(2),
    decline_reason           varchar(100),
    transaction_status       varchar(20)   NOT NULL,
    is_on_us                 boolean       NOT NULL DEFAULT false,
    clearing_date            date,
    settlement_date          date,
    interchange_fee_amount   numeric(19,4),
    fraud_score              smallint,
    original_card_transaction_ref varchar(35),
    cbs_hold_ref             varchar(50),
    cbs_transaction_ref      varchar(35),
    CONSTRAINT pk_card_transaction PRIMARY KEY (card_transaction_id, transaction_at),
    CONSTRAINT uq_card_transaction_ref UNIQUE (card_transaction_ref, transaction_at),
    CONSTRAINT fk_card_transaction__card     FOREIGN KEY (card_id)         REFERENCES core.card (card_id),
    CONSTRAINT fk_card_transaction__merchant FOREIGN KEY (merchant_id)     REFERENCES core.merchant (merchant_id),
    CONSTRAINT fk_card_transaction__terminal FOREIGN KEY (pos_terminal_id) REFERENCES core.pos_terminal (pos_terminal_id),
    CONSTRAINT ck_card_transaction_role   CHECK (role IN ('ISSUER', 'ACQUIRER', 'ON_US')),
    CONSTRAINT ck_card_transaction_party  CHECK (card_id IS NOT NULL OR merchant_id IS NOT NULL),
    CONSTRAINT ck_card_transaction_type   CHECK (transaction_type IN ('PURCHASE', 'CASH_WITHDRAWAL', 'CASH_DEPOSIT', 'REFUND', 'REVERSAL', 'CHARGEBACK', 'BALANCE_INQUIRY', 'P2P_CREDIT', 'P2P_DEBIT', 'ACCOUNT_VERIFICATION')),
    CONSTRAINT ck_card_transaction_amount CHECK (transaction_amount >= 0),
    CONSTRAINT ck_card_transaction_mcc    CHECK (mcc ~ '^[0-9]{4}$'),
    CONSTRAINT ck_card_transaction_entry  CHECK (pos_entry_mode IN ('CHIP', 'CONTACTLESS', 'MAGSTRIPE', 'MANUAL', 'ECOMMERCE', 'WALLET_TOKEN', 'CREDENTIAL_ON_FILE')),
    CONSTRAINT ck_card_transaction_3ds    CHECK (three_ds_result IN ('AUTHENTICATED', 'ATTEMPTED', 'FAILED', 'NOT_APPLICABLE')),
    CONSTRAINT ck_card_transaction_status CHECK (transaction_status IN ('AUTHORISED', 'DECLINED', 'CLEARED', 'SETTLED', 'REVERSED', 'DISPUTED', 'EXPIRED')),
    CONSTRAINT ck_card_transaction_fraud  CHECK (fraud_score IS NULL OR fraud_score BETWEEN 0 AND 999)
) PARTITION BY RANGE (transaction_at);
COMMENT ON TABLE  core.card_transaction IS 'Card transactions where the bank is issuer and / or acquirer: authorisation, then clearing / settlement updates on the same row. Monthly range-partitioned by transaction_at. Feeds MVM payment.card_transaction.';
COMMENT ON COLUMN core.card_transaction.rrn      IS 'Retrieval reference number (12 characters) from the card network.';
COMMENT ON COLUMN core.card_transaction.atm_code IS 'Own ATM where the transaction happened (-> chn_db.atm.atm_code).';
COMMENT ON COLUMN core.card_transaction.cbs_hold_ref IS 'Authorisation block in the CBS (-> cbs_db.account_hold.hold_ref).';

CALL core.ensure_monthly_partitions('core.card_transaction', DATE '2026-01-01', 24);

/* =====================================================================================
   RECONCILIATION
   ===================================================================================== */
CREATE TABLE core.reconciliation_run (
    reconciliation_run_id    bigint GENERATED ALWAYS AS IDENTITY,
    run_ref                  varchar(30)   NOT NULL,
    reconciliation_type      varchar(20)   NOT NULL,
    correspondent_account_id bigint,
    payment_rail_id          bigint,
    business_date            date          NOT NULL,
    currency_code            char(3)       NOT NULL,
    external_statement_ref   varchar(50),
    started_at               timestamptz   NOT NULL DEFAULT now(),
    completed_at             timestamptz,
    total_items              integer       NOT NULL DEFAULT 0,
    matched_items            integer       NOT NULL DEFAULT 0,
    unmatched_items          integer       NOT NULL DEFAULT 0,
    matched_amount           numeric(19,4) NOT NULL DEFAULT 0,
    unmatched_amount         numeric(19,4) NOT NULL DEFAULT 0,
    run_status               varchar(20)   NOT NULL DEFAULT 'IN_PROGRESS',
    CONSTRAINT pk_reconciliation_run PRIMARY KEY (reconciliation_run_id),
    CONSTRAINT uq_reconciliation_run_ref UNIQUE (run_ref),
    CONSTRAINT fk_reconciliation_run__corr FOREIGN KEY (correspondent_account_id) REFERENCES core.correspondent_account (correspondent_account_id),
    CONSTRAINT fk_reconciliation_run__rail FOREIGN KEY (payment_rail_id)          REFERENCES core.payment_rail (payment_rail_id),
    CONSTRAINT ck_reconciliation_run_type   CHECK (reconciliation_type IN ('NOSTRO', 'CBAR_SETTLEMENT', 'AZIPS', 'XOHKS', 'IPS', 'CARD_SCHEME', 'ATM_CASH')),
    CONSTRAINT ck_reconciliation_run_status CHECK (run_status IN ('IN_PROGRESS', 'COMPLETED', 'COMPLETED_WITH_BREAKS', 'FAILED'))
);
COMMENT ON TABLE core.reconciliation_run IS 'A reconciliation of internal records against an external statement / settlement report for a date. Feeds MVM payment.reconciliation.';

CREATE TABLE core.reconciliation_item (
    reconciliation_item_id bigint GENERATED ALWAYS AS IDENTITY,
    reconciliation_run_id  bigint        NOT NULL,
    item_side              varchar(10)   NOT NULL,
    internal_ref           varchar(50),
    external_ref           varchar(50),
    amount                 numeric(19,4) NOT NULL,
    currency_code          char(3)       NOT NULL,
    value_date             date,
    match_status           varchar(20)   NOT NULL DEFAULT 'UNMATCHED',
    matched_item_id        bigint,
    exception_reason       varchar(300),
    resolved_at            timestamptz,
    resolved_by            varchar(100),
    CONSTRAINT pk_reconciliation_item PRIMARY KEY (reconciliation_item_id),
    CONSTRAINT fk_reconciliation_item__run     FOREIGN KEY (reconciliation_run_id) REFERENCES core.reconciliation_run (reconciliation_run_id),
    CONSTRAINT fk_reconciliation_item__matched FOREIGN KEY (matched_item_id)       REFERENCES core.reconciliation_item (reconciliation_item_id),
    CONSTRAINT ck_reconciliation_item_side   CHECK (item_side IN ('INTERNAL', 'EXTERNAL')),
    CONSTRAINT ck_reconciliation_item_ref    CHECK (internal_ref IS NOT NULL OR external_ref IS NOT NULL),
    CONSTRAINT ck_reconciliation_item_status CHECK (match_status IN ('MATCHED', 'PARTIALLY_MATCHED', 'UNMATCHED', 'EXCEPTION', 'WRITTEN_OFF'))
);
COMMENT ON TABLE  core.reconciliation_item IS 'Individual internal / external entries of a reconciliation run and their matching outcome. Feeds MVM payment.reconciliation_item.';
COMMENT ON COLUMN core.reconciliation_item.internal_ref IS 'payment_order_ref, card_transaction_ref or cbs transaction_ref of the internal entry.';
