-- los_db : audit + soft-delete columns / triggers, then status-history triggers.
CALL core.apply_standard_columns('core');

CREATE TRIGGER trg_credit_application_status_history
    AFTER INSERT OR UPDATE OF application_status ON core.credit_application
    FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('application_status', 'credit_application_status_history', 'credit_application_id');

CREATE TRIGGER trg_loan_account_status_history
    AFTER INSERT OR UPDATE OF loan_status ON core.loan_account
    FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('loan_status', 'loan_status_history', 'loan_account_id');
