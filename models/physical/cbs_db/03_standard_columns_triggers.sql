-- cbs_db : audit + soft-delete columns / triggers, then status-history triggers.
CALL core.apply_standard_columns('core');

CREATE TRIGGER trg_customer_status_history
    AFTER INSERT OR UPDATE OF customer_status ON core.customer
    FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('customer_status', 'customer_status_history', 'customer_id');

CREATE TRIGGER trg_account_status_history
    AFTER INSERT OR UPDATE OF account_status ON core.account
    FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('account_status', 'account_status_history', 'account_id');
