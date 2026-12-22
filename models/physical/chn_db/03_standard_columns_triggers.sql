-- chn_db : audit + soft-delete columns and triggers.
-- No status-history tables: channel master data changes are captured by CDC (row_version / updated_at),
-- and the event tables (atm_transaction, login_event, digital_session, interaction) are themselves history.
CALL core.apply_standard_columns('core');
