-- mdm_db : audit + soft-delete columns and triggers on every table.
-- Reference data has no status-history tables; changes are captured by CDC (row_version / updated_at)
-- and by effective-dated rows (valid_from / valid_to, effective_from / effective_to).
CALL core.apply_standard_columns('core');
