-- pay_db : business-key and access-path indexes
CREATE UNIQUE INDEX uq_ips_proxy_active   ON core.ips_proxy (alias_type, alias_value) WHERE proxy_status = 'ACTIVE' AND NOT is_deleted;
CREATE UNIQUE INDEX uq_payment_order_uetr ON core.payment_order (uetr) WHERE uetr IS NOT NULL;
CREATE UNIQUE INDEX uq_card_pan_hash_live ON core.card (pan_hash) WHERE card_status NOT IN ('EXPIRED', 'REPLACED', 'CLOSED') AND NOT is_deleted;

CREATE INDEX ix_beneficiary_owner        ON core.beneficiary (owner_cif_no);
CREATE INDEX ix_ips_proxy_cif            ON core.ips_proxy (cif_no);
CREATE INDEX ix_fx_conversion_cif        ON core.fx_conversion (cif_no, trade_at DESC);
CREATE INDEX ix_payment_order_cif        ON core.payment_order (cif_no, created_at DESC);
CREATE INDEX ix_payment_order_debtor     ON core.payment_order (debtor_iban);
CREATE INDEX ix_payment_order_creditor   ON core.payment_order (creditor_iban);
CREATE INDEX ix_payment_order_open       ON core.payment_order (payment_status, requested_execution_date) WHERE payment_status NOT IN ('COMPLETED', 'REJECTED', 'RETURNED', 'CANCELLED', 'FAILED');
CREATE INDEX ix_payment_order_value_date ON core.payment_order (value_date);
CREATE INDEX ix_payment_message_clearing ON core.payment_message (clearing_reference);
CREATE INDEX ix_card_cif                 ON core.card (cif_no);
CREATE INDEX ix_card_account             ON core.card (account_no);
CREATE INDEX ix_card_expiry              ON core.card (expiry_date) WHERE card_status = 'ACTIVE';
CREATE INDEX ix_merchant_cif             ON core.merchant (cif_no);
CREATE INDEX ix_card_transaction_card    ON core.card_transaction (card_id, transaction_at);
CREATE INDEX ix_card_transaction_rrn     ON core.card_transaction (rrn);
CREATE INDEX ix_card_transaction_token   ON core.card_transaction (card_token, transaction_at);
CREATE INDEX ix_reconciliation_item_refs ON core.reconciliation_item (internal_ref, external_ref);

CALL core.create_missing_fk_indexes('core');
