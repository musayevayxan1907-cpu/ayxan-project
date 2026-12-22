-- pay_db : audit + soft-delete columns / triggers, then status-history triggers.
CALL core.apply_standard_columns('core');

-- payment_status_event doubles as the payment-order status history (plus application-written exception events)
CREATE TRIGGER trg_payment_order_status_history
    AFTER INSERT OR UPDATE OF payment_status ON core.payment_order
    FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('payment_status', 'payment_status_event', 'payment_order_id');

CREATE TRIGGER trg_card_status_history
    AFTER INSERT OR UPDATE OF card_status ON core.card
    FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('card_status', 'card_status_history', 'card_id');
