-- mdm_db : lookup / code tables
CALL core.create_lookup('lkp_region_type',           'Administrative division type of Azerbaijan (economic region, city, rayon, settlement).');
CALL core.create_lookup('lkp_rate_type',             'Exchange-rate type (CBAR official, bank cash / non-cash buy & sell, card rate).');
CALL core.create_lookup('lkp_day_type',              'Calendar day classification (public holiday, transferred rest day, working weekend).');
CALL core.create_lookup('lkp_product_family',        'Top-level product family of the bank product catalogue.');
CALL core.create_lookup('lkp_classification_system', 'Industry classification standard.');
CALL core.create_lookup('lkp_benchmark_type',        'Interest-rate benchmark type.');
CALL core.create_lookup('lkp_risk_level',            'Generic risk level scale.');
CALL core.create_lookup('lkp_day_count_convention',  'Interest day-count convention.');
CALL core.create_lookup('lkp_language',              'Supported communication languages (ISO 639-1, upper-cased code).');

INSERT INTO core.lkp_region_type (code, name_en, name_az, sort_order) VALUES
 ('ECONOMIC_REGION', 'Economic region',               'İqtisadi rayon', 1),
 ('CITY',            'City of republican subordination', 'Respublika tabeli şəhər', 2),
 ('RAYON',           'District (rayon)',              'Rayon', 3),
 ('CITY_DISTRICT',   'City district',                 'Şəhər rayonu', 4),
 ('SETTLEMENT',      'Settlement / village',          'Qəsəbə / kənd', 5);

INSERT INTO core.lkp_rate_type (code, name_en, sort_order) VALUES
 ('CBAR_OFFICIAL',     'CBAR official rate', 1),
 ('CASH_BUY',          'Bank cash buy rate', 2),
 ('CASH_SELL',         'Bank cash sell rate', 3),
 ('NONCASH_BUY',       'Bank non-cash buy rate', 4),
 ('NONCASH_SELL',      'Bank non-cash sell rate', 5),
 ('CARD_BUY',          'Card transaction buy rate', 6),
 ('CARD_SELL',         'Card transaction sell rate', 7),
 ('INTERBANK_MID',     'Interbank market mid rate', 8);

INSERT INTO core.lkp_day_type (code, name_en, name_az, sort_order) VALUES
 ('PUBLIC_HOLIDAY',    'Public holiday',                         'Bayram günü', 1),
 ('TRANSFERRED_REST',  'Rest day transferred by Cabinet decision', 'Köçürülmüş istirahət günü', 2),
 ('WORKING_WEEKEND',   'Weekend day declared a working day',     'İş günü elan edilmiş həftəsonu', 3),
 ('MOURNING_DAY',      'Day of mourning (working, commemorative)', 'Hüzn günü', 4),
 ('PARTIAL_DAY',       'Shortened business day',                 'Qısaldılmış iş günü', 5);

INSERT INTO core.lkp_product_family (code, name_en, sort_order) VALUES
 ('CURRENT_ACCOUNT', 'Current account', 1),
 ('SAVINGS',         'Savings / demand deposit', 2),
 ('TERM_DEPOSIT',    'Term deposit', 3),
 ('LOAN',            'Loan', 4),
 ('CREDIT_LINE',     'Credit line', 5),
 ('OVERDRAFT',       'Overdraft', 6),
 ('CARD',            'Payment card', 7),
 ('PAYMENT_SERVICE', 'Payment service', 8);

INSERT INTO core.lkp_classification_system (code, name_en, name_az, sort_order) VALUES
 ('IFNT',       'Azerbaijan classifier of economic activities (NACE Rev.2 based)', 'İqtisadi Fəaliyyət Növlərinin Təsnifatı', 1),
 ('NACE_REV2',  'EU NACE Rev.2', NULL, 2),
 ('ISIC_REV4',  'UN ISIC Rev.4', NULL, 3),
 ('MCC',        'Card Merchant Category Code (ISO 18245)', NULL, 4);

INSERT INTO core.lkp_benchmark_type (code, name_en, sort_order) VALUES
 ('CENTRAL_BANK_POLICY', 'Central bank policy / refinancing rate', 1),
 ('CENTRAL_BANK_CORRIDOR', 'Central bank interest-rate corridor bound', 2),
 ('INTERBANK',           'Interbank offered rate', 3),
 ('RISK_FREE',           'Overnight risk-free rate', 4),
 ('INTERNAL_BASE',       'Bank internal base rate', 5);

INSERT INTO core.lkp_risk_level (code, name_en, name_az, sort_order) VALUES
 ('LOW',        'Low',        'Aşağı', 1),
 ('MEDIUM',     'Medium',     'Orta', 2),
 ('HIGH',       'High',       'Yüksək', 3),
 ('VERY_HIGH',  'Very high',  'Çox yüksək', 4),
 ('PROHIBITED', 'Prohibited', 'Qadağan', 5);

INSERT INTO core.lkp_day_count_convention (code, name_en, sort_order) VALUES
 ('ACT_365', 'Actual/365 Fixed', 1),
 ('ACT_360', 'Actual/360', 2),
 ('ACT_ACT', 'Actual/Actual', 3),
 ('D30_360', '30/360', 4);

INSERT INTO core.lkp_language (code, name_en, name_az, sort_order) VALUES
 ('AZ', 'Azerbaijani', 'Azərbaycan dili', 1),
 ('EN', 'English',     'İngilis dili', 2),
 ('RU', 'Russian',     'Rus dili', 3);
