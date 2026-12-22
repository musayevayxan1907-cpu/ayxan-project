/* Behavioural smoke test for los_db. Runs in one transaction and ROLLS BACK - leaves no data. */
BEGIN;
SET LOCAL app.username = 'smoke_test';

INSERT INTO core.loan_product (loan_product_code, product_type_code, product_name, loan_purpose, customer_type_scope,
                               min_amount, max_amount, min_term_months, max_term_months, min_rate, max_rate)
VALUES ('CONS_AZN', 'LOAN_CONSUMER', 'Consumer loan AZN', 'CONSUMER', 'INDIVIDUAL', 500, 50000, 6, 60, 14, 28);

INSERT INTO core.credit_application (application_no, cif_no, loan_product_id, loan_purpose, requested_amount,
                                     requested_currency_code, requested_term_months, channel_code)
SELECT 'APP0001', '0000000001', loan_product_id, 'CONSUMER', 10000, 'AZN', 24, 'MOBILE_BANKING'
FROM core.loan_product WHERE loan_product_code = 'CONS_AZN';

UPDATE core.credit_application SET application_status = 'SUBMITTED', submitted_at = now() WHERE application_no = 'APP0001';
UPDATE core.credit_application SET application_status = 'APPROVED' WHERE application_no = 'APP0001';

INSERT INTO core.facility (facility_no, cif_no, credit_application_id, facility_type, currency_code, committed_amount,
                           available_from, maturity_date, branch_code)
SELECT 'FAC0001', '0000000001', credit_application_id, 'TERM_LOAN', 'AZN', 10000, DATE '2026-11-20', DATE '2028-11-20', '001'
FROM core.credit_application WHERE application_no = 'APP0001';

INSERT INTO core.loan_account (loan_account_no, contract_no, contract_date, facility_id, loan_product_id, cif_no, currency_code,
                               principal_amount, rate_type, interest_rate, repayment_method, term_months, maturity_date,
                               settlement_account_no, branch_code)
SELECT 'LN0001', 'CN-0001', DATE '2026-11-20', f.facility_id, p.loan_product_id, '0000000001', 'AZN',
       10000, 'FIXED', 18, 'ANNUITY', 24, DATE '2028-11-20', '00000000000000000001', '001'
FROM core.facility f, core.loan_product p WHERE f.facility_no = 'FAC0001' AND p.loan_product_code = 'CONS_AZN';

UPDATE core.loan_account SET loan_status = 'ACTIVE', disbursed_amount = 10000, outstanding_principal = 10000 WHERE loan_account_no = 'LN0001';

INSERT INTO core.repayment_schedule (loan_account_id, installment_no, due_date, opening_principal, principal_due, interest_due, fee_due, closing_principal)
SELECT loan_account_id, 1, DATE '2026-12-20', 10000, 349.24, 150.00, 0.76, 9650.76 FROM core.loan_account WHERE loan_account_no = 'LN0001';

INSERT INTO core.repayment (repayment_ref, loan_account_id, value_date, amount, currency_code, principal_component,
                            interest_component, fee_component, repayment_type, repayment_source, repayment_status)
SELECT 'RP0001', loan_account_id, DATE '2026-12-20', 500, 'AZN', 349.24, 150.00, 0.76, 'SCHEDULED', 'AUTO_DEBIT', 'ALLOCATED'
FROM core.loan_account WHERE loan_account_no = 'LN0001';

INSERT INTO core.repayment_allocation (repayment_id, repayment_schedule_id, principal_amount, interest_amount, fee_amount)
SELECT r.repayment_id, s.repayment_schedule_id, 349.24, 150.00, 0.76
FROM core.repayment r, core.repayment_schedule s WHERE r.repayment_ref = 'RP0001' AND s.installment_no = 1;

INSERT INTO core.credit_review (review_ref, cif_no, facility_id, review_type, review_date, review_status,
                                previous_asset_classification, new_asset_classification, previous_ifrs9_stage, new_ifrs9_stage,
                                recommended_action, committee_level, committee_decision, next_review_due_date)
SELECT 'CR0001', '0000000001', facility_id, 'ANNUAL', DATE '2026-11-20', 'APPROVED', 'STANDARD', 'WATCH', 1, 2,
       'WATCHLIST', 'BRANCH_COMMITTEE', 'APPROVED', DATE '2027-11-20'
FROM core.facility WHERE facility_no = 'FAC0001';

DO $$
DECLARE v_app int; v_loan int; v_total numeric; v_cls text;
BEGIN
    SELECT count(*) INTO v_app FROM core.credit_application_status_history h
      JOIN core.credit_application a USING (credit_application_id) WHERE a.application_no = 'APP0001';
    IF v_app <> 3 THEN RAISE EXCEPTION 'expected 3 application status rows (DRAFT, SUBMITTED, APPROVED), got %', v_app; END IF;

    SELECT count(*) INTO v_loan FROM core.loan_status_history h
      JOIN core.loan_account l USING (loan_account_id) WHERE l.loan_account_no = 'LN0001';
    IF v_loan <> 2 THEN RAISE EXCEPTION 'expected 2 loan status rows, got %', v_loan; END IF;

    SELECT total_due INTO v_total FROM core.repayment_schedule WHERE installment_no = 1;
    IF v_total <> 500.00 THEN RAISE EXCEPTION 'generated total_due wrong: %', v_total; END IF;

    SELECT new_asset_classification INTO v_cls FROM core.credit_review WHERE review_ref = 'CR0001';
    IF v_cls <> 'WATCH' THEN RAISE EXCEPTION 'credit review not stored'; END IF;
END $$;

-- credit review must target a facility or a loan; repayment split must equal the amount when ALLOCATED
DO $$
BEGIN
    BEGIN
        INSERT INTO core.credit_review (review_ref, cif_no, review_type, review_date) VALUES ('CR0002', '0000000001', 'ANNUAL', current_date);
        RAISE EXCEPTION 'credit review without facility / loan accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO core.repayment (repayment_ref, loan_account_id, value_date, amount, currency_code, principal_component,
                                    repayment_type, repayment_source, repayment_status)
        SELECT 'RP0002', loan_account_id, current_date, 100, 'AZN', 90, 'SCHEDULED', 'CASH', 'ALLOCATED'
        FROM core.loan_account WHERE loan_account_no = 'LN0001';
        RAISE EXCEPTION 'unbalanced repayment split accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $$;

SELECT 'los_db smoke test PASSED' AS result;
ROLLBACK;
