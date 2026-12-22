-- crm_db : business-key and access-path indexes
CREATE UNIQUE INDEX uq_kyc_record_current     ON core.kyc_record (cif_no) WHERE is_current AND cif_no IS NOT NULL AND NOT is_deleted;
CREATE UNIQUE INDEX uq_risk_rating_active     ON core.customer_risk_rating (cif_no) WHERE rating_status = 'ACTIVE' AND NOT is_deleted;
CREATE UNIQUE INDEX uq_segment_primary_open   ON core.customer_segment_assignment (cif_no) WHERE is_primary AND valid_to IS NULL AND NOT is_deleted;
CREATE UNIQUE INDEX uq_rm_assignment_primary  ON core.rm_assignment (cif_no) WHERE rm_role = 'PRIMARY_RM' AND valid_to IS NULL AND NOT is_deleted;
CREATE UNIQUE INDEX uq_consent_active         ON core.consent (cif_no, consent_type) WHERE consent_status = 'GRANTED' AND cif_no IS NOT NULL AND NOT is_deleted;

CREATE INDEX ix_prospect_fin            ON core.prospect (fin)  WHERE fin IS NOT NULL;
CREATE INDEX ix_prospect_voen           ON core.prospect (voen) WHERE voen IS NOT NULL;
CREATE INDEX ix_prospect_phone          ON core.prospect (mobile_phone);
CREATE INDEX ix_onboarding_case_cif     ON core.onboarding_case (cif_no);
CREATE INDEX ix_onboarding_case_open    ON core.onboarding_case (case_status, sla_due_at) WHERE case_status NOT IN ('COMPLETED', 'REJECTED', 'WITHDRAWN');
CREATE INDEX ix_kyc_record_cif          ON core.kyc_record (cif_no);
CREATE INDEX ix_kyc_record_review_due   ON core.kyc_record (next_review_due_on) WHERE is_current;
CREATE INDEX ix_party_document_cif      ON core.party_document (cif_no);
CREATE INDEX ix_party_document_expiry   ON core.party_document (expiry_date) WHERE verification_status = 'VERIFIED';
CREATE INDEX ix_screening_check_cif     ON core.screening_check (cif_no, screened_at DESC);
CREATE INDEX ix_screening_check_pending ON core.screening_check (match_status) WHERE decision IS NULL;
CREATE INDEX ix_customer_risk_rating_cif ON core.customer_risk_rating (cif_no, valid_from DESC);
CREATE INDEX ix_consent_cif             ON core.consent (cif_no);
CREATE INDEX ix_rm_assignment_employee  ON core.rm_assignment (employee_code);

CALL core.create_missing_fk_indexes('core');
