-- chn_db : business-key and access-path indexes
CREATE UNIQUE INDEX uq_digital_user_login ON core.digital_user (lower(login_name)) WHERE NOT is_deleted;

CREATE INDEX ix_branch_region          ON core.branch (region_code);
CREATE INDEX ix_atm_region             ON core.atm (region_code);
CREATE INDEX ix_atm_transaction_atm    ON core.atm_transaction (atm_id, transaction_at);
CREATE INDEX ix_atm_transaction_card   ON core.atm_transaction (card_token, transaction_at);
CREATE INDEX ix_digital_user_cif       ON core.digital_user (cif_no);
CREATE INDEX ix_digital_session_user   ON core.digital_session (digital_user_id, started_at DESC);
CREATE INDEX ix_login_event_user       ON core.login_event (digital_user_id, event_at);
CREATE INDEX ix_login_event_ip         ON core.login_event (ip_address, event_at);
CREATE INDEX ix_interaction_cif        ON core.interaction (cif_no, started_at DESC);
CREATE INDEX ix_interaction_complaints ON core.interaction (started_at) WHERE is_complaint;

CALL core.create_missing_fk_indexes('core');
