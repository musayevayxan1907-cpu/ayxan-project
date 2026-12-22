-- crm_db : tables
-- Standard audit / soft-delete columns are appended by 03_standard_columns_triggers.sql.
-- Cross-system references (no FK, business key only):
--   cif_no                                   -> cbs_db.customer.cif_no (assigned when the CBS opens the customer)
--   employee_code / branch_code / channel_code -> chn_db
--   product_type_code / country_code / currency_code -> mdm_db

CREATE TABLE core.prospect (
    prospect_id           bigint GENERATED ALWAYS AS IDENTITY,
    prospect_no           varchar(20)  NOT NULL,
    prospect_type         varchar(20)  NOT NULL,
    last_name             varchar(100),
    first_name            varchar(100),
    patronymic            varchar(100),
    legal_name            varchar(300),
    fin                   char(7),
    voen                  char(10),
    date_of_birth         date,
    mobile_phone          varchar(16),
    email                 varchar(254),
    lead_source           varchar(20)  NOT NULL,
    interested_product_type_code varchar(30),
    prospect_status       varchar(20)  NOT NULL DEFAULT 'NEW',
    assigned_employee_code varchar(20),
    converted_cif_no      varchar(10),
    converted_at          timestamptz,
    lost_reason           varchar(300),
    CONSTRAINT pk_prospect PRIMARY KEY (prospect_id),
    CONSTRAINT uq_prospect_no UNIQUE (prospect_no),
    CONSTRAINT ck_prospect_type   CHECK (prospect_type IN ('INDIVIDUAL', 'SOLE_PROPRIETOR', 'LEGAL_ENTITY')),
    CONSTRAINT ck_prospect_name   CHECK (last_name IS NOT NULL OR legal_name IS NOT NULL),
    CONSTRAINT ck_prospect_fin    CHECK (fin ~ '^[0-9A-Z]{7}$'),
    CONSTRAINT ck_prospect_voen   CHECK (voen ~ '^[0-9]{10}$'),
    CONSTRAINT ck_prospect_phone  CHECK (mobile_phone ~ '^\+[1-9][0-9]{6,14}$'),
    CONSTRAINT ck_prospect_source CHECK (lead_source IN ('BRANCH', 'WEBSITE', 'MOBILE_APP', 'CALL_CENTER', 'REFERRAL', 'PARTNER', 'CAMPAIGN')),
    CONSTRAINT ck_prospect_status CHECK (prospect_status IN ('NEW', 'CONTACTED', 'QUALIFIED', 'CONVERTED', 'LOST')),
    CONSTRAINT ck_prospect_cif    CHECK (converted_cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_prospect_converted CHECK (prospect_status <> 'CONVERTED' OR converted_cif_no IS NOT NULL)
);
COMMENT ON TABLE core.prospect IS 'Leads / prospective customers before a CIF exists. Feeds MVM customer.party (lifecycle_status = prospect).';

CREATE TABLE core.onboarding_case (
    onboarding_case_id      bigint GENERATED ALWAYS AS IDENTITY,
    case_no                 varchar(20)   NOT NULL,
    onboarding_type         varchar(30)   NOT NULL,
    customer_type           varchar(20)   NOT NULL,
    prospect_id             bigint,
    cif_no                  varchar(10),
    requested_product_type_code varchar(30),
    case_status             varchar(30)   NOT NULL DEFAULT 'DRAFT',
    status_reason           varchar(300),
    priority                varchar(10)   NOT NULL DEFAULT 'NORMAL',
    channel_code            varchar(20)   NOT NULL,
    branch_code             varchar(10),
    assigned_employee_code  varchar(20),
    submitted_at            timestamptz,
    sla_due_at              timestamptz,
    completed_at            timestamptz,
    purpose_of_relationship varchar(300),
    source_of_funds         varchar(300),
    expected_monthly_turnover_amount numeric(19,4),
    expected_turnover_currency_code  char(3),
    e_signature_method      varchar(20),
    rejection_reason        varchar(500),
    CONSTRAINT pk_onboarding_case PRIMARY KEY (onboarding_case_id),
    CONSTRAINT uq_onboarding_case_no UNIQUE (case_no),
    CONSTRAINT fk_onboarding_case__prospect FOREIGN KEY (prospect_id) REFERENCES core.prospect (prospect_id),
    CONSTRAINT fk_onboarding_case__status   FOREIGN KEY (case_status) REFERENCES core.lkp_onboarding_status (code),
    CONSTRAINT ck_onboarding_case_type     CHECK (onboarding_type IN ('NEW_TO_BANK', 'NEW_PRODUCT', 'SEGMENT_UPGRADE', 'REACTIVATION')),
    CONSTRAINT ck_onboarding_case_ctype    CHECK (customer_type IN ('INDIVIDUAL', 'SOLE_PROPRIETOR', 'LEGAL_ENTITY')),
    CONSTRAINT ck_onboarding_case_priority CHECK (priority IN ('LOW', 'NORMAL', 'HIGH', 'VIP')),
    CONSTRAINT ck_onboarding_case_esign    CHECK (e_signature_method IN ('ASAN_IMZA', 'SIMA', 'WET_SIGNATURE', 'OTP')),
    CONSTRAINT ck_onboarding_case_cif      CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_onboarding_case_party    CHECK (prospect_id IS NOT NULL OR cif_no IS NOT NULL),
    CONSTRAINT ck_onboarding_case_done     CHECK (case_status <> 'COMPLETED' OR cif_no IS NOT NULL)
);
COMMENT ON TABLE  core.onboarding_case IS 'Workflow case for onboarding a new customer or selling a new product to an existing one. Cross-system key = case_no. Feeds MVM customer.onboarding_case.';
COMMENT ON COLUMN core.onboarding_case.cif_no IS 'Existing customer (NEW_PRODUCT) or CIF assigned by the CBS when the case completes (NEW_TO_BANK).';
COMMENT ON COLUMN core.onboarding_case.e_signature_method IS 'How the applicant signed: ASAN İmza (mobile e-signature), SİMA (digital identity / signature app), wet signature, or OTP.';

CREATE TABLE core.onboarding_case_status_history (
    onboarding_case_status_history_id bigint GENERATED ALWAYS AS IDENTITY,
    onboarding_case_id bigint       NOT NULL,
    previous_status    varchar(30),
    new_status         varchar(30)  NOT NULL,
    changed_at         timestamptz  NOT NULL DEFAULT now(),
    changed_by         varchar(100),
    change_reason      varchar(300),
    CONSTRAINT pk_onboarding_case_status_history PRIMARY KEY (onboarding_case_status_history_id),
    CONSTRAINT fk_onboarding_case_status_history__case FOREIGN KEY (onboarding_case_id) REFERENCES core.onboarding_case (onboarding_case_id)
);
COMMENT ON TABLE core.onboarding_case_status_history IS 'Trigger-maintained history of onboarding case status (SLA / funnel analytics).';

CREATE TABLE core.onboarding_step (
    onboarding_step_id  bigint GENERATED ALWAYS AS IDENTITY,
    onboarding_case_id  bigint       NOT NULL,
    step_code           varchar(30)  NOT NULL,
    step_seq            smallint     NOT NULL,
    step_status         varchar(20)  NOT NULL DEFAULT 'PENDING',
    started_at          timestamptz,
    completed_at        timestamptz,
    performed_by        varchar(100),
    outcome_note        varchar(1000),
    CONSTRAINT pk_onboarding_step PRIMARY KEY (onboarding_step_id),
    CONSTRAINT uq_onboarding_step UNIQUE (onboarding_case_id, step_code),
    CONSTRAINT fk_onboarding_step__case FOREIGN KEY (onboarding_case_id) REFERENCES core.onboarding_case (onboarding_case_id),
    CONSTRAINT ck_onboarding_step_code   CHECK (step_code IN ('IDENTITY_VERIFICATION', 'E_GOV_DATA_RETRIEVAL', 'DOCUMENT_COLLECTION', 'SCREENING', 'RISK_ASSESSMENT', 'APPROVAL', 'CUSTOMER_CREATION', 'PRODUCT_OPENING', 'WELCOME')),
    CONSTRAINT ck_onboarding_step_status CHECK (step_status IN ('PENDING', 'IN_PROGRESS', 'COMPLETED', 'FAILED', 'SKIPPED'))
);
COMMENT ON TABLE core.onboarding_step IS 'Workflow steps of an onboarding case. Feeds MVM customer.onboarding_case (workflow_stage, stage_entry_timestamp).';

CREATE TABLE core.kyc_record (
    kyc_record_id                bigint GENERATED ALWAYS AS IDENTITY,
    kyc_ref                      varchar(20)  NOT NULL,
    cif_no                       varchar(10),
    onboarding_case_id           bigint,
    kyc_status                   varchar(20)  NOT NULL DEFAULT 'PENDING',
    status_reason                varchar(300),
    due_diligence_level          varchar(20)  NOT NULL DEFAULT 'STANDARD',
    review_trigger               varchar(20)  NOT NULL DEFAULT 'ONBOARDING',
    pep_category                 varchar(20)  NOT NULL DEFAULT 'NOT_PEP',
    identity_verified            boolean      NOT NULL DEFAULT false,
    identity_verification_method varchar(20),
    address_verified             boolean      NOT NULL DEFAULT false,
    source_of_funds_verified     boolean      NOT NULL DEFAULT false,
    source_of_wealth_verified    boolean      NOT NULL DEFAULT false,
    beneficial_ownership_verified boolean     NOT NULL DEFAULT false,
    documentation_complete       boolean      NOT NULL DEFAULT false,
    approved_at                  timestamptz,
    approved_by                  varchar(100),
    last_review_on               date,
    next_review_due_on           date,
    is_current                   boolean      NOT NULL DEFAULT true,
    CONSTRAINT pk_kyc_record PRIMARY KEY (kyc_record_id),
    CONSTRAINT uq_kyc_record_ref UNIQUE (kyc_ref),
    CONSTRAINT fk_kyc_record__case   FOREIGN KEY (onboarding_case_id)  REFERENCES core.onboarding_case (onboarding_case_id),
    CONSTRAINT fk_kyc_record__status FOREIGN KEY (kyc_status)          REFERENCES core.lkp_kyc_status (code),
    CONSTRAINT fk_kyc_record__cdd    FOREIGN KEY (due_diligence_level) REFERENCES core.lkp_due_diligence_level (code),
    CONSTRAINT fk_kyc_record__pep    FOREIGN KEY (pep_category)        REFERENCES core.lkp_pep_category (code),
    CONSTRAINT ck_kyc_record_cif     CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_kyc_record_party   CHECK (cif_no IS NOT NULL OR onboarding_case_id IS NOT NULL),
    CONSTRAINT ck_kyc_record_trigger CHECK (review_trigger IN ('ONBOARDING', 'PERIODIC', 'RISK_EVENT', 'DATA_CHANGE', 'REGULATORY', 'CUSTOMER_REQUEST')),
    CONSTRAINT ck_kyc_record_idv     CHECK (identity_verification_method IN ('IN_PERSON', 'VIDEO_KYC', 'E_GOV_REGISTRY', 'ASAN_IMZA', 'SIMA', 'BIOMETRIC'))
);
COMMENT ON TABLE  core.kyc_record IS 'Customer due-diligence (KYC / CDD / EDD) record. One current record per customer (is_current); superseded records are kept. Cross-system key = kyc_ref. Feeds MVM customer.kyc_record and the KYC attributes of customer.party.';
COMMENT ON COLUMN core.kyc_record.identity_verification_method IS 'IN_PERSON (branch), VIDEO_KYC (remote), E_GOV_REGISTRY (state registry lookup via FİN), ASAN_IMZA / SIMA (qualified e-signature), BIOMETRIC.';

CREATE TABLE core.kyc_status_history (
    kyc_status_history_id bigint GENERATED ALWAYS AS IDENTITY,
    kyc_record_id   bigint       NOT NULL,
    previous_status varchar(30),
    new_status      varchar(30)  NOT NULL,
    changed_at      timestamptz  NOT NULL DEFAULT now(),
    changed_by      varchar(100),
    change_reason   varchar(300),
    CONSTRAINT pk_kyc_status_history PRIMARY KEY (kyc_status_history_id),
    CONSTRAINT fk_kyc_status_history__kyc FOREIGN KEY (kyc_record_id) REFERENCES core.kyc_record (kyc_record_id)
);
COMMENT ON TABLE core.kyc_status_history IS 'Trigger-maintained history of kyc_status changes.';

CREATE TABLE core.kyc_review_event (
    kyc_review_event_id   bigint GENERATED ALWAYS AS IDENTITY,
    review_ref            varchar(20)  NOT NULL,
    kyc_record_id         bigint       NOT NULL,
    review_type           varchar(20)  NOT NULL,
    review_status         varchar(20)  NOT NULL DEFAULT 'INITIATED',
    trigger_reason        varchar(300),
    started_at            timestamptz  NOT NULL DEFAULT now(),
    completed_at          timestamptz,
    risk_level_before     varchar(20),
    risk_level_after      varchar(20),
    review_outcome        varchar(30),
    reviewer_employee_code varchar(20),
    approver_employee_code varchar(20),
    str_filed             boolean      NOT NULL DEFAULT false,
    str_reference         varchar(50),
    notes                 varchar(2000),
    CONSTRAINT pk_kyc_review_event PRIMARY KEY (kyc_review_event_id),
    CONSTRAINT uq_kyc_review_event_ref UNIQUE (review_ref),
    CONSTRAINT fk_kyc_review_event__kyc    FOREIGN KEY (kyc_record_id)     REFERENCES core.kyc_record (kyc_record_id),
    CONSTRAINT fk_kyc_review_event__before FOREIGN KEY (risk_level_before) REFERENCES core.lkp_risk_level (code),
    CONSTRAINT fk_kyc_review_event__after  FOREIGN KEY (risk_level_after)  REFERENCES core.lkp_risk_level (code),
    CONSTRAINT ck_kyc_review_event_type    CHECK (review_type IN ('PERIODIC', 'TRIGGERED', 'EDD', 'EXIT')),
    CONSTRAINT ck_kyc_review_event_status  CHECK (review_status IN ('INITIATED', 'IN_PROGRESS', 'PENDING_APPROVAL', 'COMPLETED', 'ESCALATED', 'CANCELLED')),
    CONSTRAINT ck_kyc_review_event_outcome CHECK (review_outcome IN ('NO_CHANGE', 'UPGRADED', 'DOWNGRADED', 'ESCALATED_TO_EDD', 'RELATIONSHIP_EXITED')),
    CONSTRAINT ck_kyc_review_event_str     CHECK (NOT str_filed OR str_reference IS NOT NULL)
);
COMMENT ON TABLE  core.kyc_review_event IS 'Periodic or event-driven KYC reviews of a customer. Feeds MVM customer.kyc_review_event.';
COMMENT ON COLUMN core.kyc_review_event.str_filed IS 'A suspicious transaction report was filed with the Financial Monitoring Service (Maliyyə Monitorinqi Xidməti) as a result of the review.';

CREATE TABLE core.party_document (
    party_document_id     bigint GENERATED ALWAYS AS IDENTITY,
    document_ref          varchar(30)  NOT NULL,
    cif_no                varchar(10),
    onboarding_case_id    bigint,
    kyc_record_id         bigint,
    document_type         varchar(30)  NOT NULL,
    document_series       varchar(10),
    document_number       varchar(50),
    issuing_country_code  char(3),
    issuing_authority     varchar(200),
    issue_date            date,
    expiry_date           date,
    storage_uri           varchar(500) NOT NULL,
    file_format           varchar(10)  NOT NULL,
    file_size_kb          integer,
    sha256_hash           char(64),
    verification_status   varchar(20)  NOT NULL DEFAULT 'UNVERIFIED',
    verification_method   varchar(20),
    verified_at           timestamptz,
    verified_by           varchar(100),
    rejection_reason      varchar(300),
    retention_until       date,
    CONSTRAINT pk_party_document PRIMARY KEY (party_document_id),
    CONSTRAINT uq_party_document_ref UNIQUE (document_ref),
    CONSTRAINT fk_party_document__case FOREIGN KEY (onboarding_case_id) REFERENCES core.onboarding_case (onboarding_case_id),
    CONSTRAINT fk_party_document__kyc  FOREIGN KEY (kyc_record_id)      REFERENCES core.kyc_record (kyc_record_id),
    CONSTRAINT fk_party_document__type FOREIGN KEY (document_type)      REFERENCES core.lkp_document_type (code),
    CONSTRAINT ck_party_document_owner  CHECK (cif_no IS NOT NULL OR onboarding_case_id IS NOT NULL),
    CONSTRAINT ck_party_document_format CHECK (file_format IN ('PDF', 'JPEG', 'PNG', 'TIFF', 'XML', 'MP4')),
    CONSTRAINT ck_party_document_hash   CHECK (sha256_hash ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_party_document_status CHECK (verification_status IN ('UNVERIFIED', 'PENDING_REVIEW', 'VERIFIED', 'REJECTED', 'EXPIRED')),
    CONSTRAINT ck_party_document_method CHECK (verification_method IN ('MANUAL', 'OCR', 'BIOMETRIC_MATCH', 'E_GOV_REGISTRY', 'VIDEO_KYC'))
);
COMMENT ON TABLE  core.party_document IS 'Metadata of KYC documents stored in the document management system (the file itself is in object storage at storage_uri). Feeds MVM customer.party_document.';

CREATE TABLE core.screening_check (
    screening_check_id  bigint GENERATED ALWAYS AS IDENTITY,
    screening_ref       varchar(30)  NOT NULL,
    cif_no              varchar(10),
    onboarding_case_id  bigint,
    kyc_record_id       bigint,
    screened_name       varchar(300) NOT NULL,
    screened_role       varchar(20)  NOT NULL DEFAULT 'CUSTOMER',
    screening_type      varchar(30)  NOT NULL,
    screening_list      varchar(30)  NOT NULL,
    list_version        varchar(50),
    screened_at         timestamptz  NOT NULL DEFAULT now(),
    match_status        varchar(20)  NOT NULL,
    match_score         numeric(5,2),
    matched_entry_name  varchar(300),
    matched_entry_id    varchar(100),
    decision            varchar(20),
    decided_by          varchar(100),
    decided_at          timestamptz,
    decision_note       varchar(1000),
    CONSTRAINT pk_screening_check PRIMARY KEY (screening_check_id),
    CONSTRAINT uq_screening_check_ref UNIQUE (screening_ref),
    CONSTRAINT fk_screening_check__case FOREIGN KEY (onboarding_case_id) REFERENCES core.onboarding_case (onboarding_case_id),
    CONSTRAINT fk_screening_check__kyc  FOREIGN KEY (kyc_record_id)      REFERENCES core.kyc_record (kyc_record_id),
    CONSTRAINT fk_screening_check__type FOREIGN KEY (screening_type)     REFERENCES core.lkp_screening_type (code),
    CONSTRAINT fk_screening_check__list FOREIGN KEY (screening_list)     REFERENCES core.lkp_screening_list (code),
    CONSTRAINT ck_screening_check_role     CHECK (screened_role IN ('CUSTOMER', 'UBO', 'DIRECTOR', 'SIGNATORY', 'RELATED_PARTY')),
    CONSTRAINT ck_screening_check_match    CHECK (match_status IN ('NO_MATCH', 'POTENTIAL_MATCH', 'CONFIRMED_MATCH', 'FALSE_POSITIVE')),
    CONSTRAINT ck_screening_check_score    CHECK (match_score IS NULL OR match_score BETWEEN 0 AND 100),
    CONSTRAINT ck_screening_check_decision CHECK (decision IN ('CLEAR', 'ESCALATE', 'BLOCK', 'EXIT'))
);
COMMENT ON TABLE core.screening_check IS 'Customer / related-party screening against sanctions, PEP and adverse-media lists (onboarding and ongoing). Feeds MVM customer.kyc_record (pep / adverse media results), customer.risk_rating (sanctions status) and customer.party (is_pep, is_sanctioned).';

CREATE TABLE core.customer_risk_rating (
    customer_risk_rating_id bigint GENERATED ALWAYS AS IDENTITY,
    rating_ref              varchar(20)  NOT NULL,
    cif_no                  varchar(10)  NOT NULL,
    kyc_record_id           bigint,
    risk_level              varchar(20)  NOT NULL,
    risk_score              numeric(6,2),
    customer_type_score     numeric(6,2),
    geography_score         numeric(6,2),
    product_channel_score   numeric(6,2),
    behaviour_score         numeric(6,2),
    methodology             varchar(20)  NOT NULL DEFAULT 'RULE_BASED',
    model_version           varchar(20),
    is_override             boolean      NOT NULL DEFAULT false,
    override_reason         varchar(500),
    rated_at                timestamptz  NOT NULL DEFAULT now(),
    valid_from              date         NOT NULL DEFAULT current_date,
    valid_to                date,
    rating_status           varchar(20)  NOT NULL DEFAULT 'ACTIVE',
    approved_by             varchar(100),
    CONSTRAINT pk_customer_risk_rating PRIMARY KEY (customer_risk_rating_id),
    CONSTRAINT uq_customer_risk_rating_ref UNIQUE (rating_ref),
    CONSTRAINT fk_customer_risk_rating__kyc   FOREIGN KEY (kyc_record_id) REFERENCES core.kyc_record (kyc_record_id),
    CONSTRAINT fk_customer_risk_rating__level FOREIGN KEY (risk_level)    REFERENCES core.lkp_risk_level (code),
    CONSTRAINT ck_customer_risk_rating_cif      CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_customer_risk_rating_method   CHECK (methodology IN ('RULE_BASED', 'MODEL', 'MANUAL')),
    CONSTRAINT ck_customer_risk_rating_override CHECK (NOT is_override OR override_reason IS NOT NULL),
    CONSTRAINT ck_customer_risk_rating_status   CHECK (rating_status IN ('PENDING_APPROVAL', 'ACTIVE', 'SUPERSEDED', 'REJECTED')),
    CONSTRAINT ck_customer_risk_rating_valid    CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE core.customer_risk_rating IS 'AML customer risk ratings. Each re-rating inserts a new row and closes the previous one (valid_to, status SUPERSEDED), so the table is its own history. Feeds MVM customer.risk_rating and party.risk_rating.';

CREATE TABLE core.segment (
    segment_id          bigint GENERATED ALWAYS AS IDENTITY,
    segment_code        varchar(20)   NOT NULL,
    segment_name        varchar(100)  NOT NULL,
    customer_type_scope varchar(20)   NOT NULL,
    description         varchar(500),
    min_relationship_balance_azn numeric(19,4),
    max_relationship_balance_azn numeric(19,4),
    min_annual_revenue_azn       numeric(19,4),
    max_annual_revenue_azn       numeric(19,4),
    service_level       varchar(20)   NOT NULL DEFAULT 'STANDARD',
    segment_status      varchar(20)   NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT pk_segment PRIMARY KEY (segment_id),
    CONSTRAINT uq_segment_code UNIQUE (segment_code),
    CONSTRAINT ck_segment_scope   CHECK (customer_type_scope IN ('INDIVIDUAL', 'BUSINESS', 'ALL')),
    CONSTRAINT ck_segment_service CHECK (service_level IN ('BASIC', 'STANDARD', 'PREMIUM', 'PRIVATE')),
    CONSTRAINT ck_segment_status  CHECK (segment_status IN ('ACTIVE', 'INACTIVE'))
);
COMMENT ON TABLE core.segment IS 'Customer segment definitions (e.g. MASS, MASS_AFFLUENT, PREMIUM, PRIVATE, MICRO, SME, CORPORATE). Feeds MVM customer.segment.';

CREATE TABLE core.customer_segment_assignment (
    customer_segment_assignment_id bigint GENERATED ALWAYS AS IDENTITY,
    cif_no            varchar(10)  NOT NULL,
    segment_id        bigint       NOT NULL,
    assignment_method varchar(20)  NOT NULL DEFAULT 'RULE',
    is_primary        boolean      NOT NULL DEFAULT true,
    assigned_at       timestamptz  NOT NULL DEFAULT now(),
    assigned_by       varchar(100),
    valid_from        date         NOT NULL DEFAULT current_date,
    valid_to          date,
    reason            varchar(300),
    CONSTRAINT pk_customer_segment_assignment PRIMARY KEY (customer_segment_assignment_id),
    CONSTRAINT fk_customer_segment_assignment__segment FOREIGN KEY (segment_id) REFERENCES core.segment (segment_id),
    CONSTRAINT ck_customer_segment_assignment_cif    CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_customer_segment_assignment_method CHECK (assignment_method IN ('RULE', 'MANUAL', 'MODEL', 'MIGRATION')),
    CONSTRAINT ck_customer_segment_assignment_valid  CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE core.customer_segment_assignment IS 'Effective-dated assignment of customers to segments (open row = valid_to IS NULL). Feeds MVM customer.party_segment_assignment.';

CREATE TABLE core.consent (
    consent_id          bigint GENERATED ALWAYS AS IDENTITY,
    consent_ref         varchar(30)  NOT NULL,
    cif_no              varchar(10),
    prospect_id         bigint,
    consent_type        varchar(30)  NOT NULL,
    consent_status      varchar(20)  NOT NULL DEFAULT 'GRANTED',
    granted_at          timestamptz  NOT NULL,
    withdrawn_at        timestamptz,
    expires_on          date,
    channel_code        varchar(20),
    signature_method    varchar(20),
    consent_text_version varchar(20) NOT NULL,
    evidence_document_ref varchar(30),
    CONSTRAINT pk_consent PRIMARY KEY (consent_id),
    CONSTRAINT uq_consent_ref UNIQUE (consent_ref),
    CONSTRAINT fk_consent__prospect FOREIGN KEY (prospect_id)  REFERENCES core.prospect (prospect_id),
    CONSTRAINT fk_consent__type     FOREIGN KEY (consent_type) REFERENCES core.lkp_consent_type (code),
    CONSTRAINT ck_consent_party     CHECK (cif_no IS NOT NULL OR prospect_id IS NOT NULL),
    CONSTRAINT ck_consent_status    CHECK (consent_status IN ('GRANTED', 'WITHDRAWN', 'EXPIRED')),
    CONSTRAINT ck_consent_withdrawn CHECK (consent_status <> 'WITHDRAWN' OR withdrawn_at IS NOT NULL),
    CONSTRAINT ck_consent_signature CHECK (signature_method IN ('WET_SIGNATURE', 'ASAN_IMZA', 'SIMA', 'OTP', 'CHECKBOX'))
);
COMMENT ON TABLE core.consent IS 'Customer consents (personal data processing, credit bureau inquiry, marketing, e-statements, biometrics, state-registry data access). Feeds MVM customer.individual_profile consent flags.';

CREATE TABLE core.rm_assignment (
    rm_assignment_id  bigint GENERATED ALWAYS AS IDENTITY,
    cif_no            varchar(10)  NOT NULL,
    employee_code     varchar(20)  NOT NULL,
    rm_role           varchar(20)  NOT NULL DEFAULT 'PRIMARY_RM',
    valid_from        date         NOT NULL DEFAULT current_date,
    valid_to          date,
    assignment_reason varchar(300),
    CONSTRAINT pk_rm_assignment PRIMARY KEY (rm_assignment_id),
    CONSTRAINT ck_rm_assignment_cif   CHECK (cif_no ~ '^[0-9]{10}$'),
    CONSTRAINT ck_rm_assignment_role  CHECK (rm_role IN ('PRIMARY_RM', 'SECONDARY_RM', 'SERVICE_OFFICER', 'CREDIT_OFFICER')),
    CONSTRAINT ck_rm_assignment_valid CHECK (valid_to IS NULL OR valid_to >= valid_from)
);
COMMENT ON TABLE  core.rm_assignment IS 'Assignment of relationship managers / service officers to customers, effective-dated.';
COMMENT ON COLUMN core.rm_assignment.employee_code IS '-> chn_db.employee.employee_code';
