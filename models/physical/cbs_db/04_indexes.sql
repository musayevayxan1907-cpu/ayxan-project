-- cbs_db : business-key and access-path indexes
-- Business keys: unique among non-deleted rows.
CREATE UNIQUE INDEX uq_customer_cif           ON core.customer (cif_no)               WHERE NOT is_deleted;
CREATE UNIQUE INDEX uq_individual_customer_fin ON core.individual_customer (fin)       WHERE fin IS NOT NULL AND NOT is_deleted;
CREATE UNIQUE INDEX uq_corporate_customer_voen ON core.corporate_customer (voen)       WHERE NOT is_deleted;
CREATE UNIQUE INDEX uq_account_no             ON core.account (account_no)            WHERE NOT is_deleted;
CREATE UNIQUE INDEX uq_account_iban           ON core.account (iban)                  WHERE NOT is_deleted;
CREATE UNIQUE INDEX uq_customer_id_document   ON core.customer_id_document (document_type, coalesce(document_series, ''), document_number, issuing_country_code) WHERE NOT is_deleted;
CREATE UNIQUE INDEX uq_account_holder_active  ON core.account_holder (account_id, customer_id, holder_role) WHERE holder_status = 'ACTIVE' AND NOT is_deleted;

-- One primary address / contact per type and customer
CREATE UNIQUE INDEX uq_customer_address_primary ON core.customer_address (customer_id, address_type) WHERE is_primary AND valid_to IS NULL AND NOT is_deleted;
CREATE UNIQUE INDEX uq_customer_contact_primary ON core.customer_contact (customer_id, contact_type) WHERE is_primary AND valid_to IS NULL AND NOT is_deleted;

-- Access paths
CREATE INDEX ix_customer_display_name   ON core.customer (lower(display_name));
CREATE INDEX ix_customer_branch         ON core.customer (home_branch_code);
CREATE INDEX ix_individual_customer_name_dob ON core.individual_customer (lower(last_name), lower(first_name), date_of_birth);
CREATE INDEX ix_customer_contact_value  ON core.customer_contact (lower(contact_value));
CREATE INDEX ix_account_status          ON core.account (account_status) WHERE account_status <> 'CLOSED';
CREATE INDEX ix_account_maturity        ON core.account (maturity_date) WHERE maturity_date IS NOT NULL AND account_status = 'ACTIVE';
CREATE INDEX ix_account_hold_active     ON core.account_hold (account_id) WHERE hold_status IN ('ACTIVE', 'PARTIALLY_RELEASED');
CREATE INDEX ix_account_transaction_account_date ON core.account_transaction (account_id, booking_date);
CREATE INDEX ix_account_transaction_source       ON core.account_transaction (source_system, source_reference);
CREATE INDEX ix_account_balance_date    ON core.account_balance (balance_date);
CREATE INDEX ix_standing_order_next     ON core.standing_order (next_execution_date) WHERE order_status = 'ACTIVE';

CALL core.create_missing_fk_indexes('core');
