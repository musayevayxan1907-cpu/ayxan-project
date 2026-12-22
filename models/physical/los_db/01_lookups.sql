-- los_db : lookup / code tables
CALL core.create_lookup('lkp_application_status',   'Credit application workflow status.');
CALL core.create_lookup('lkp_loan_status',          'Loan account lifecycle status.');
CALL core.create_lookup('lkp_asset_classification', 'CBAR asset-quality classification category.');
CALL core.create_lookup('lkp_loan_purpose',         'Loan purpose.');
CALL core.create_lookup('lkp_collateral_type',      'Collateral type.');
CALL core.create_lookup('lkp_party_role',           'Role of a party in a credit application / loan.');

INSERT INTO core.lkp_application_status (code, name_en, name_az, sort_order) VALUES
 ('DRAFT',                  'Draft',                       'Qaralama', 1),
 ('SUBMITTED',              'Submitted',                   'Təqdim edilib', 2),
 ('BUREAU_CHECK',           'Credit bureau / registry check', 'Kredit tarixçəsinin yoxlanması', 3),
 ('UNDERWRITING',           'Underwriting',                'Kredit təhlili', 4),
 ('PENDING_APPROVAL',       'Pending credit committee / approver', 'Təsdiq gözləyir', 5),
 ('APPROVED',               'Approved',                    'Təsdiqlənib', 6),
 ('CONDITIONALLY_APPROVED', 'Approved with conditions',    'Şərtlərlə təsdiqlənib', 7),
 ('DECLINED',               'Declined',                    'İmtina edilib', 8),
 ('WITHDRAWN',              'Withdrawn by applicant',      'Geri götürülüb', 9),
 ('CONTRACTED',             'Contract signed',             'Müqavilə bağlanıb', 10),
 ('DISBURSED',              'Disbursed (loan booked)',     'Kredit verilib', 11),
 ('EXPIRED',                'Offer expired',               'Təklifin müddəti bitib', 12);

INSERT INTO core.lkp_loan_status (code, name_en, name_az, sort_order) VALUES
 ('PENDING_DISBURSEMENT', 'Pending disbursement', 'Ödəniş gözləyir', 1),
 ('ACTIVE',               'Active - performing',  'Aktiv', 2),
 ('OVERDUE',              'Overdue',              'Vaxtı keçmiş', 3),
 ('RESTRUCTURED',         'Restructured',         'Restrukturizasiya edilib', 4),
 ('NON_PERFORMING',       'Non-performing',       'Qeyri-işlək', 5),
 ('WRITTEN_OFF',          'Written off (off-balance)', 'Balansdan silinib', 6),
 ('CLOSED',               'Repaid / closed',      'Bağlanıb', 7),
 ('CANCELLED',            'Cancelled before disbursement', 'Ləğv edilib', 8);

INSERT INTO core.lkp_asset_classification (code, name_en, name_az, sort_order) VALUES
 ('STANDARD',    'Standard',     'Standart', 1),
 ('WATCH',       'Under watch',  'Nəzarət altında', 2),
 ('SUBSTANDARD', 'Substandard',  'Qeyri-standart', 3),
 ('DOUBTFUL',    'Doubtful',     'Şübhəli', 4),
 ('LOSS',        'Loss',         'Ümidsiz', 5);

INSERT INTO core.lkp_loan_purpose (code, name_en, name_az, sort_order) VALUES
 ('CONSUMER',          'Consumer (cash) loan',          'İstehlak krediti', 1),
 ('POS_INSTALMENT',    'Point-of-sale instalment loan', 'Mağazada nisyə / taksit krediti', 2),
 ('MORTGAGE',          'Mortgage',                      'İpoteka krediti', 3),
 ('AUTO',              'Car loan',                      'Avtomobil krediti', 4),
 ('EDUCATION',         'Education loan',                'Təhsil krediti', 5),
 ('GOLD_PLEDGE',       'Gold-secured loan',             'Qızıl girovu ilə kredit', 6),
 ('BUSINESS_WORKING_CAPITAL', 'Business - working capital', 'Dövriyyə vəsaitinin artırılması', 7),
 ('BUSINESS_INVESTMENT',      'Business - investment',      'İnvestisiya krediti', 8),
 ('AGRICULTURE',       'Agricultural loan',             'Kənd təsərrüfatı krediti', 9),
 ('REFINANCING',       'Refinancing',                   'Yenidən maliyyələşdirmə', 10),
 ('CREDIT_CARD',       'Credit card limit',             'Kredit kartı limiti', 11),
 ('OVERDRAFT',         'Overdraft',                     'Overdraft', 12);

INSERT INTO core.lkp_collateral_type (code, name_en, name_az, sort_order) VALUES
 ('REAL_ESTATE_RESIDENTIAL', 'Residential real estate', 'Yaşayış daşınmaz əmlakı', 1),
 ('REAL_ESTATE_COMMERCIAL',  'Commercial real estate',  'Qeyri-yaşayış daşınmaz əmlakı', 2),
 ('LAND',                    'Land plot',               'Torpaq sahəsi', 3),
 ('VEHICLE',                 'Motor vehicle',           'Nəqliyyat vasitəsi', 4),
 ('CASH_DEPOSIT',            'Cash deposit with the bank', 'Bankda əmanət', 5),
 ('GOLD',                    'Gold / jewellery',        'Qızıl / zinət əşyaları', 6),
 ('EQUIPMENT',               'Equipment / machinery',   'Avadanlıq', 7),
 ('INVENTORY',               'Inventory / goods in turnover', 'Dövriyyədə olan mallar', 8),
 ('RECEIVABLES',             'Receivables',             'Debitor borcları', 9),
 ('SECURITIES',              'Securities',              'Qiymətli kağızlar', 10);

INSERT INTO core.lkp_party_role (code, name_en, name_az, sort_order) VALUES
 ('BORROWER',    'Borrower',    'Borcalan', 1),
 ('CO_BORROWER', 'Co-borrower', 'Birgə borcalan', 2),
 ('GUARANTOR',   'Guarantor',   'Zamin', 3),
 ('PLEDGOR',     'Pledgor (third-party collateral owner)', 'Girov qoyan', 4);
