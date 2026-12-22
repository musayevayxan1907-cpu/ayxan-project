-- los_db : business-key and access-path indexes
CREATE UNIQUE INDEX uq_application_party_role ON core.application_party (credit_application_id, coalesce(cif_no, fin, voen), party_role) WHERE NOT is_deleted;
CREATE UNIQUE INDEX uq_loan_rate_current      ON core.loan_rate_history (loan_account_id) WHERE effective_to IS NULL AND NOT is_deleted;

CREATE INDEX ix_credit_application_cif    ON core.credit_application (cif_no);
CREATE INDEX ix_credit_application_open   ON core.credit_application (application_status, submitted_at) WHERE application_status NOT IN ('DECLINED', 'WITHDRAWN', 'DISBURSED', 'EXPIRED');
CREATE INDEX ix_application_party_fin     ON core.application_party (fin) WHERE fin IS NOT NULL;
CREATE INDEX ix_credit_bureau_inquiry_fin ON core.credit_bureau_inquiry (subject_fin) WHERE subject_fin IS NOT NULL;
CREATE INDEX ix_facility_cif              ON core.facility (cif_no);
CREATE INDEX ix_loan_account_cif          ON core.loan_account (cif_no);
CREATE INDEX ix_loan_account_settlement   ON core.loan_account (settlement_account_no);
CREATE INDEX ix_loan_account_overdue      ON core.loan_account (days_past_due) WHERE days_past_due > 0;
CREATE INDEX ix_repayment_schedule_due    ON core.repayment_schedule (due_date) WHERE is_current_version AND installment_status IN ('SCHEDULED', 'DUE', 'PARTIALLY_PAID', 'OVERDUE');
CREATE INDEX ix_repayment_value_date      ON core.repayment (loan_account_id, value_date);
CREATE INDEX ix_collateral_owner          ON core.collateral (owner_cif_no);
CREATE INDEX ix_collateral_registry       ON core.collateral (registry_type, registry_number);
CREATE INDEX ix_guarantee_guarantor       ON core.guarantee (guarantor_cif_no);
CREATE INDEX ix_delinquency_snapshot_date ON core.delinquency_snapshot (snapshot_date);
CREATE INDEX ix_loan_provision_date       ON core.loan_provision (reporting_date);
CREATE INDEX ix_credit_review_cif         ON core.credit_review (cif_no, review_date DESC);
CREATE INDEX ix_credit_review_due         ON core.credit_review (next_review_due_date) WHERE review_status = 'APPROVED';

CALL core.create_missing_fk_indexes('core');
