-- pay_db : lookup / code tables
CALL core.create_lookup('lkp_payment_type',   'Business type of a payment order.');
CALL core.create_lookup('lkp_payment_status', 'Payment order processing status.');
CALL core.create_lookup('lkp_return_reason',  'Payment return / reject reason (ISO 20022 external reason codes).');
CALL core.create_lookup('lkp_card_scheme',    'Card payment scheme.');
CALL core.create_lookup('lkp_card_status',    'Card lifecycle status.');

INSERT INTO core.lkp_payment_type (code, name_en, name_az, sort_order) VALUES
 ('DOMESTIC_TRANSFER',      'Domestic interbank transfer (AZN)',     'Ölkədaxili köçürmə', 1),
 ('INSTANT_TRANSFER',       'Instant transfer (IPS)',                 'Ani ödəniş', 2),
 ('BUDGET_PAYMENT',         'Payment to the state budget / treasury', 'Büdcəyə ödəniş', 3),
 ('INTERNATIONAL_TRANSFER', 'Cross-border / foreign-currency transfer (SWIFT)', 'Beynəlxalq köçürmə', 4),
 ('INTERNAL_TRANSFER',      'On-us transfer between accounts',        'Bank daxili köçürmə', 5),
 ('CARD_TO_CARD',           'Card-to-card transfer',                  'Kartdan karta köçürmə', 6),
 ('UTILITY_BILL',           'Utility / bill payment',                 'Kommunal ödəniş', 7),
 ('SALARY',                 'Salary / payroll credit',                'Əməkhaqqı ödənişi', 8),
 ('LOAN_REPAYMENT',         'Loan repayment transfer',                'Kredit ödənişi', 9);

INSERT INTO core.lkp_payment_status (code, name_en, sort_order) VALUES
 ('RECEIVED',         'Received / captured', 1),
 ('VALIDATED',        'Validated', 2),
 ('PENDING_APPROVAL', 'Waiting for (second) approval', 3),
 ('SCREENING',        'Sanctions / AML screening', 4),
 ('ON_HOLD',          'On hold (screening hit / manual review)', 5),
 ('FUNDS_RESERVED',   'Funds reserved on debtor account', 6),
 ('SENT',             'Sent to clearing / correspondent', 7),
 ('ACCEPTED',         'Accepted by clearing / receiver', 8),
 ('SETTLED',          'Settled', 9),
 ('COMPLETED',        'Completed (credited / debited)', 10),
 ('REJECTED',         'Rejected', 11),
 ('RETURNED',         'Returned', 12),
 ('CANCELLED',        'Cancelled', 13),
 ('FAILED',           'Technical failure', 14);

INSERT INTO core.lkp_return_reason (code, name_en, sort_order) VALUES
 ('AC01', 'Incorrect account number', 1),
 ('AC04', 'Closed account number', 2),
 ('AC06', 'Blocked account', 3),
 ('AG01', 'Transaction forbidden on this account type', 4),
 ('AM04', 'Insufficient funds', 5),
 ('AM05', 'Duplication', 6),
 ('BE01', 'Inconsistent with end customer (name / tax id mismatch)', 7),
 ('DUPL', 'Duplicate payment', 8),
 ('FOCR', 'Following cancellation request', 9),
 ('FF01', 'Invalid file / message format', 10),
 ('MS03', 'Reason not specified', 11),
 ('RC01', 'Bank identifier incorrect', 12),
 ('RR04', 'Regulatory reason', 13),
 ('CUST', 'Requested by customer', 14);

INSERT INTO core.lkp_card_scheme (code, name_en, sort_order) VALUES
 ('VISA',       'Visa', 1),
 ('MASTERCARD', 'Mastercard', 2),
 ('UNIONPAY',   'UnionPay', 3),
 ('AMEX',       'American Express', 4),
 ('LOCAL',      'Domestic / private-label scheme', 5);

INSERT INTO core.lkp_card_status (code, name_en, name_az, sort_order) VALUES
 ('ORDERED',         'Ordered / in production', 'Sifariş edilib', 1),
 ('ISSUED',          'Issued, not activated',   'Buraxılıb', 2),
 ('ACTIVE',          'Active',                  'Aktiv', 3),
 ('TEMP_BLOCKED',    'Temporarily blocked',     'Müvəqqəti bloklanıb', 4),
 ('BLOCKED_LOST',    'Blocked - lost',          'İtirilib', 5),
 ('BLOCKED_STOLEN',  'Blocked - stolen',        'Oğurlanıb', 6),
 ('BLOCKED_FRAUD',   'Blocked - fraud',         'Fırıldaqçılıq səbəbindən bloklanıb', 7),
 ('EXPIRED',         'Expired',                 'Müddəti bitib', 8),
 ('REPLACED',        'Replaced (reissued)',     'Əvəz edilib', 9),
 ('CLOSED',          'Closed',                  'Bağlanıb', 10);
