-- chn_db : lookup / code tables
CALL core.create_lookup('lkp_channel_type',     'Customer channel type.');
CALL core.create_lookup('lkp_interaction_type', 'Customer interaction category.');
CALL core.create_lookup('lkp_employee_role',    'Staff role.');

INSERT INTO core.lkp_channel_type (code, name_en, name_az, sort_order) VALUES
 ('BRANCH',           'Branch / service point',   'Filial / şöbə', 1),
 ('ATM',              'ATM',                      'Bankomat', 2),
 ('PAYMENT_TERMINAL', 'Cash-in payment terminal', 'Ödəniş terminalı', 3),
 ('INTERNET_BANKING', 'Internet banking',         'İnternet bankçılıq', 4),
 ('MOBILE_BANKING',   'Mobile banking app',       'Mobil bankçılıq', 5),
 ('CONTACT_CENTER',   'Contact centre',           'Çağrı mərkəzi', 6),
 ('CHAT',             'Chat / messenger',         'Çat', 7),
 ('API',              'Open API / partner',       'Açıq API', 8),
 ('AGENT',            'Sales agent / partner point of sale', 'Agent / tərəfdaş satış nöqtəsi', 9);

INSERT INTO core.lkp_interaction_type (code, name_en, sort_order) VALUES
 ('INQUIRY',          'Information request', 1),
 ('COMPLAINT',        'Complaint', 2),
 ('SERVICE_REQUEST',  'Service request (certificate, statement, card reissue ...)', 3),
 ('CARD_BLOCK',       'Card block / unblock', 4),
 ('SALES',            'Sales / product offer', 5),
 ('ACCOUNT_OPENING',  'Account / product opening', 6),
 ('LOAN_INQUIRY',     'Loan application / inquiry', 7),
 ('COLLECTION_CALL',  'Collection / reminder call', 8),
 ('FRAUD_REPORT',     'Fraud report', 9),
 ('TECHNICAL_ISSUE',  'Technical issue', 10);

INSERT INTO core.lkp_employee_role (code, name_en, sort_order) VALUES
 ('TELLER',              'Teller / cashier', 1),
 ('CUSTOMER_SERVICE',    'Customer service officer', 2),
 ('RELATIONSHIP_MANAGER','Relationship manager', 3),
 ('CREDIT_OFFICER',      'Credit officer', 4),
 ('BRANCH_MANAGER',      'Branch manager', 5),
 ('CONTACT_CENTER_AGENT','Contact centre agent', 6),
 ('COMPLIANCE_OFFICER',  'Compliance / AML officer', 7),
 ('BACK_OFFICE',         'Back-office operator', 8);
