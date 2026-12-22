-- crm_db : audit + soft-delete columns / triggers, then status-history triggers.
CALL core.apply_standard_columns('core');

CREATE TRIGGER trg_onboarding_case_status_history
    AFTER INSERT OR UPDATE OF case_status ON core.onboarding_case
    FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('case_status', 'onboarding_case_status_history', 'onboarding_case_id');

CREATE TRIGGER trg_kyc_record_status_history
    AFTER INSERT OR UPDATE OF kyc_status ON core.kyc_record
    FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('kyc_status', 'kyc_status_history', 'kyc_record_id');
