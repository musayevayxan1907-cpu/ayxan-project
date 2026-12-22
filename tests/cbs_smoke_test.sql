/* Behavioural smoke test for cbs_db. Runs in one transaction and ROLLS BACK - leaves no data.
   Raises an exception on the first failed assertion. */
BEGIN;
SET LOCAL app.username = 'smoke_test';

INSERT INTO core.deposit_product (product_code, product_type_code, product_name, account_type)
VALUES ('CUR_AZN', 'CURRENT_ACCOUNT_RETAIL', 'Current account AZN', 'CURRENT');

INSERT INTO core.customer (cif_no, customer_type, display_name, is_resident, home_branch_code)
VALUES ('0000000001', 'INDIVIDUAL', 'Məmmədov Əli Vəli oğlu', true, '001');

INSERT INTO core.individual_customer (customer_id, fin, last_name, first_name, patronymic, gender, date_of_birth)
SELECT customer_id, '5ABC12D', 'Məmmədov', 'Əli', 'Vəli oğlu', 'M', DATE '1990-05-17' FROM core.customer WHERE cif_no = '0000000001';

INSERT INTO core.customer_contact (customer_id, contact_type, contact_value, is_primary)
SELECT customer_id, 'MOBILE', '+994501234567', true FROM core.customer WHERE cif_no = '0000000001';

INSERT INTO core.account (account_no, iban, customer_id, deposit_product_id, account_type, currency_code, branch_code)
SELECT '00000000000000000001', 'AZ21TEST00000000000000000001', c.customer_id, p.deposit_product_id, 'CURRENT', 'AZN', '001'
FROM core.customer c, core.deposit_product p WHERE c.cif_no = '0000000001' AND p.product_code = 'CUR_AZN';

-- 1. audit columns on insert
DO $$
DECLARE r record;
BEGIN
    SELECT * INTO r FROM core.account WHERE account_no = '00000000000000000001';
    IF r.row_version <> 1 OR r.created_by <> 'smoke_test' OR r.created_at IS NULL THEN
        RAISE EXCEPTION 'audit columns not set on insert: % / %', r.row_version, r.created_by;
    END IF;
END $$;

-- 2. status change -> history + row_version
SET LOCAL app.change_reason = 'opened after KYC approval';
UPDATE core.account SET account_status = 'ACTIVE', opened_on = current_date WHERE account_no = '00000000000000000001';
UPDATE core.account SET account_name = 'Salary' WHERE account_no = '00000000000000000001';

DO $$
DECLARE v_hist int; v_ver int; v_reason text;
BEGIN
    SELECT count(*), max(change_reason) FILTER (WHERE new_status = 'ACTIVE') INTO v_hist, v_reason
    FROM core.account_status_history h JOIN core.account a USING (account_id)
    WHERE a.account_no = '00000000000000000001';
    SELECT row_version INTO v_ver FROM core.account WHERE account_no = '00000000000000000001';
    IF v_hist <> 2 THEN RAISE EXCEPTION 'expected 2 status-history rows (insert + activation), got %', v_hist; END IF;
    IF v_reason IS DISTINCT FROM 'opened after KYC approval' THEN RAISE EXCEPTION 'change_reason not captured: %', v_reason; END IF;
    IF v_ver <> 3 THEN RAISE EXCEPTION 'expected row_version 3, got %', v_ver; END IF;
END $$;

-- 3. posting lands in the right monthly partition
INSERT INTO core.account_transaction (booking_date, transaction_ref, account_id, transaction_type, debit_credit, amount, currency_code, amount_azn, value_date)
SELECT DATE '2026-11-20', 'TX0001', account_id, 'CASH_DEPOSIT', 'C', 100, 'AZN', 100, DATE '2026-11-20'
FROM core.account WHERE account_no = '00000000000000000001';

DO $$
DECLARE v_part text;
BEGIN
    SELECT tableoid::regclass::text INTO v_part FROM core.account_transaction WHERE transaction_ref = 'TX0001';
    IF v_part <> 'core.account_transaction_p202611' THEN RAISE EXCEPTION 'wrong partition: %', v_part; END IF;
END $$;

-- 4. physical delete is blocked, soft delete works
DO $$
BEGIN
    BEGIN
        DELETE FROM core.customer_contact WHERE contact_value = '+994501234567';
        RAISE EXCEPTION 'hard delete was NOT blocked';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM LIKE 'hard delete was NOT blocked' THEN RAISE; END IF;
    END;
END $$;

UPDATE core.customer_contact SET is_deleted = true WHERE contact_value = '+994501234567';
DO $$
DECLARE r record;
BEGIN
    SELECT * INTO r FROM core.customer_contact WHERE contact_value = '+994501234567';
    IF r.deleted_at IS NULL OR r.deleted_by <> 'smoke_test' THEN RAISE EXCEPTION 'soft delete metadata not set'; END IF;
END $$;

-- 5. validation rules reject bad identifiers
DO $$
BEGIN
    BEGIN
        INSERT INTO core.customer (cif_no, customer_type, display_name, is_resident, home_branch_code)
        VALUES ('12AB', 'INDIVIDUAL', 'x', true, '001');
        RAISE EXCEPTION 'bad CIF accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        UPDATE core.account SET iban = 'AZ21TEST00000000000000000099' WHERE account_no = '00000000000000000001';
        RAISE EXCEPTION 'IBAN / account_no mismatch accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $$;

SELECT 'cbs_db smoke test PASSED' AS result;
ROLLBACK;
