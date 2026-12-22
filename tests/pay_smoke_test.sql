/* Behavioural smoke test for pay_db. Runs in one transaction and ROLLS BACK - leaves no data. */
BEGIN;
SET LOCAL app.username = 'smoke_test';

INSERT INTO core.payment_rail (rail_code, rail_name, operator_name, settlement_model, message_standard)
VALUES ('XOHKS', 'Low-value payments clearing', 'CBAR', 'DEFERRED_NET', 'ISO20022');

INSERT INTO core.payment_order (payment_order_ref, payment_type, payment_rail_id, direction, cif_no, debtor_name, debtor_iban,
                                creditor_name, creditor_iban, creditor_tax_id, amount, currency_code, payment_purpose, channel_code)
SELECT 'PO0001', 'DOMESTIC_TRANSFER', payment_rail_id, 'OUTGOING', '0000000001', 'Məmmədov Əli', 'AZ21TEST00000000000000000001',
       'ABC MMC', 'AZ77OTHR00000000000000000002', '1234567891', 250, 'AZN', 'Müqavilə üzrə ödəniş', 'MOBILE_BANKING'
FROM core.payment_rail WHERE rail_code = 'XOHKS';

UPDATE core.payment_order SET payment_status = 'SCREENING'   WHERE payment_order_ref = 'PO0001';
UPDATE core.payment_order SET payment_status = 'SENT'        WHERE payment_order_ref = 'PO0001';
UPDATE core.payment_order SET payment_purpose = 'Müqavilə №5' WHERE payment_order_ref = 'PO0001';  -- not a status change

DO $$
DECLARE v int;
BEGIN
    SELECT count(*) INTO v FROM core.payment_status_event e JOIN core.payment_order o USING (payment_order_id)
    WHERE o.payment_order_ref = 'PO0001';
    IF v <> 3 THEN RAISE EXCEPTION 'expected 3 status events (RECEIVED, SCREENING, SENT), got %', v; END IF;
END $$;

-- budget payment requires budget codes
DO $$
BEGIN
    BEGIN
        INSERT INTO core.payment_order (payment_order_ref, payment_type, direction, debtor_name, debtor_iban, creditor_name,
                                        creditor_iban, amount, currency_code, payment_purpose, channel_code)
        VALUES ('PO0002', 'BUDGET_PAYMENT', 'OUTGOING', 'x', 'AZ21TEST00000000000000000001', 'Treasury',
                'AZ77OTHR00000000000000000002', 10, 'AZN', 'tax', 'BRANCH');
        RAISE EXCEPTION 'budget payment without budget codes accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $$;

-- card: status history + partitioned card transaction
INSERT INTO core.card_product (card_product_code, product_type_code, card_product_name, card_scheme, card_type, card_tier, bin)
VALUES ('VISA_CLASSIC_AZN', 'CARD_DEBIT', 'Visa Classic AZN', 'VISA', 'DEBIT', 'CLASSIC', '41697300');

INSERT INTO core.card (card_token, masked_pan, pan_hash, card_product_id, cif_no, account_no, embossed_name, expiry_date)
SELECT 'tok_0001', '416973******1234', repeat('a', 64), card_product_id, '0000000001', '00000000000000000001', 'ALI MAMMADOV', DATE '2029-11-30'
FROM core.card_product WHERE card_product_code = 'VISA_CLASSIC_AZN';
UPDATE core.card SET card_status = 'ACTIVE', activated_at = now() WHERE card_token = 'tok_0001';

INSERT INTO core.card_transaction (transaction_at, card_transaction_ref, card_id, card_token, transaction_type,
                                   transaction_amount, transaction_currency_code, mcc, transaction_status)
SELECT TIMESTAMPTZ '2026-11-20 10:15:00+04', 'CT0001', card_id, card_token, 'PURCHASE', 12.50, 'AZN', '5411', 'AUTHORISED'
FROM core.card WHERE card_token = 'tok_0001';

DO $$
DECLARE v int; v_part text;
BEGIN
    SELECT count(*) INTO v FROM core.card_status_history h JOIN core.card c USING (card_id) WHERE c.card_token = 'tok_0001';
    IF v <> 2 THEN RAISE EXCEPTION 'expected 2 card status rows, got %', v; END IF;
    SELECT tableoid::regclass::text INTO v_part FROM core.card_transaction WHERE card_transaction_ref = 'CT0001';
    IF v_part <> 'core.card_transaction_p202611' THEN RAISE EXCEPTION 'wrong partition: %', v_part; END IF;
END $$;

SELECT 'pay_db smoke test PASSED' AS result;
ROLLBACK;
