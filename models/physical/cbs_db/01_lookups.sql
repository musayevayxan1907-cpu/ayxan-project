-- cbs_db : lookup / code tables
CALL core.create_lookup('lkp_customer_type',      'Customer (party) type.');
CALL core.create_lookup('lkp_customer_status',    'Customer lifecycle status in the CIF.');
CALL core.create_lookup('lkp_legal_form',         'Legal form of a non-individual customer.');
CALL core.create_lookup('lkp_id_document_type',   'Identity / registration document type.');
CALL core.create_lookup('lkp_address_type',       'Address purpose.');
CALL core.create_lookup('lkp_contact_type',       'Contact channel type.');
CALL core.create_lookup('lkp_relationship_type',  'Customer-to-party relationship type (ownership, control, representation, family).');
CALL core.create_lookup('lkp_account_type',       'Deposit / current account type.');
CALL core.create_lookup('lkp_account_status',     'Account lifecycle status.');
CALL core.create_lookup('lkp_holder_role',        'Role of a customer on an account.');
CALL core.create_lookup('lkp_transaction_type',   'Account posting (transaction) type.');
CALL core.create_lookup('lkp_hold_type',          'Reason category of an amount block (hold / arrest) on an account.');
CALL core.create_lookup('lkp_limit_type',         'Account limit type.');
CALL core.create_lookup('lkp_fee_type',           'Fee / commission type.');
CALL core.create_lookup('lkp_frequency',          'Recurrence frequency.');

INSERT INTO core.lkp_customer_type (code, name_en, name_az, sort_order) VALUES
 ('INDIVIDUAL',            'Individual (natural person)',          'Fiziki şəxs', 1),
 ('SOLE_PROPRIETOR',       'Individual entrepreneur',               'Fərdi sahibkar', 2),
 ('LEGAL_ENTITY',          'Legal entity',                          'Hüquqi şəxs', 3),
 ('GOVERNMENT',            'Government / budget organisation',      'Dövlət / büdcə təşkilatı', 4),
 ('FINANCIAL_INSTITUTION', 'Financial institution',                 'Maliyyə təşkilatı', 5);

INSERT INTO core.lkp_customer_status (code, name_en, name_az, sort_order) VALUES
 ('ACTIVE',   'Active',   'Aktiv', 1),
 ('DORMANT',  'Dormant',  'Passiv', 2),
 ('BLOCKED',  'Blocked',  'Bloklanmış', 3),
 ('DECEASED', 'Deceased', 'Vəfat etmiş', 4),
 ('CLOSED',   'Closed',   'Bağlı', 5),
 ('MERGED',   'Merged into another CIF (duplicate)', 'Birləşdirilmiş', 6);

INSERT INTO core.lkp_legal_form (code, name_en, name_az, sort_order) VALUES
 ('LLC',                   'Limited liability company',            'Məhdud Məsuliyyətli Cəmiyyət (MMC)', 1),
 ('OJSC',                  'Open joint-stock company',             'Açıq Səhmdar Cəmiyyəti (ASC)', 2),
 ('CJSC',                  'Closed joint-stock company',           'Qapalı Səhmdar Cəmiyyəti (QSC)', 3),
 ('STATE_ENTERPRISE',      'State enterprise / public legal entity', 'Dövlət müəssisəsi / publik hüquqi şəxs', 4),
 ('NGO',                   'Non-governmental organisation',        'Qeyri-hökumət təşkilatı', 5),
 ('FOREIGN_BRANCH',        'Branch of a foreign legal entity',     'Xarici hüquqi şəxsin filialı', 6),
 ('REPRESENTATIVE_OFFICE', 'Representative office',                'Nümayəndəlik', 7),
 ('INDIVIDUAL_ENTREPRENEUR', 'Individual entrepreneur (no legal entity)', 'Fərdi sahibkar', 8),
 ('OTHER',                 'Other',                                'Digər', 99);

INSERT INTO core.lkp_id_document_type (code, name_en, name_az, sort_order) VALUES
 ('NATIONAL_ID_CARD',      'Azerbaijani identity card',                 'Şəxsiyyət vəsiqəsi', 1),
 ('PASSPORT_AZ',           'Azerbaijani passport',                      'Azərbaycan Respublikası pasportu', 2),
 ('FOREIGN_PASSPORT',      'Foreign passport',                          'Xarici pasport', 3),
 ('PERMANENT_RESIDENCE',   'Permanent residence permit (DYİ)',          'Daimi yaşamaq icazəsi', 4),
 ('TEMPORARY_RESIDENCE',   'Temporary residence permit (MYİ)',          'Müvəqqəti yaşamaq icazəsi', 5),
 ('BIRTH_CERTIFICATE',     'Birth certificate (minors)',                'Doğum haqqında şəhadətnamə', 6),
 ('STATELESS_ID',          'Identity document of stateless person',     'Vətəndaşlığı olmayan şəxsin vəsiqəsi', 7),
 ('STATE_REGISTRATION',    'State registration certificate / extract',  'Dövlət qeydiyyatı haqqında şəhadətnamə / çıxarış', 8),
 ('TAXPAYER_CERTIFICATE',  'Taxpayer (VÖEN) registration certificate',  'VÖEN şəhadətnaməsi', 9),
 ('FOREIGN_REGISTRATION',  'Foreign company registration document',     'Xarici şirkətin qeydiyyat sənədi', 10);

INSERT INTO core.lkp_address_type (code, name_en, name_az, sort_order) VALUES
 ('REGISTRATION', 'Registered (propiska) address', 'Qeydiyyat ünvanı', 1),
 ('ACTUAL',       'Actual residence address',      'Faktiki yaşayış ünvanı', 2),
 ('LEGAL',        'Legal address (entities)',      'Hüquqi ünvan', 3),
 ('OPERATING',    'Operating / business address',  'Fəaliyyət ünvanı', 4),
 ('MAILING',      'Mailing address',               'Poçt ünvanı', 5),
 ('WORK',         'Work address',                  'İş ünvanı', 6);

INSERT INTO core.lkp_contact_type (code, name_en, name_az, sort_order) VALUES
 ('MOBILE',   'Mobile phone',   'Mobil telefon', 1),
 ('LANDLINE', 'Landline phone', 'Stasionar telefon', 2),
 ('EMAIL',    'E-mail',         'Elektron poçt', 3),
 ('FAX',      'Fax',            'Faks', 4),
 ('WEBSITE',  'Website',        'Veb sayt', 5);

INSERT INTO core.lkp_relationship_type (code, name_en, name_az, sort_order) VALUES
 ('UBO',                  'Ultimate beneficial owner',   'Son benefisiar mülkiyyətçi', 1),
 ('SHAREHOLDER',          'Shareholder / founder',       'Təsisçi / səhmdar', 2),
 ('DIRECTOR',             'Director / executive head',   'İcra başçısı / direktor', 3),
 ('CHIEF_ACCOUNTANT',     'Chief accountant',            'Baş mühasib', 4),
 ('AUTHORISED_SIGNATORY', 'Authorised signatory',        'İmza hüququ olan şəxs', 5),
 ('POWER_OF_ATTORNEY',    'Attorney (by power of attorney)', 'Etibarnamə üzrə nümayəndə', 6),
 ('LEGAL_GUARDIAN',       'Legal guardian / parent of a minor', 'Qəyyum / valideyn', 7),
 ('SPOUSE',               'Spouse',                      'Həyat yoldaşı', 8),
 ('PARENT_COMPANY',       'Parent company',              'Ana şirkət', 9),
 ('SUBSIDIARY',           'Subsidiary',                  'Törəmə şirkət', 10),
 ('PEP_ASSOCIATE',        'Close associate / family of a PEP', 'Siyasi xadimlə əlaqəli şəxs', 11);

INSERT INTO core.lkp_account_type (code, name_en, name_az, sort_order) VALUES
 ('CURRENT',        'Current account',               'Cari hesab', 1),
 ('CARD',           'Card account',                  'Kart hesabı', 2),
 ('SAVINGS',        'Savings (demand) deposit',      'Tələbli əmanət', 3),
 ('TERM_DEPOSIT',   'Term deposit',                  'Müddətli əmanət', 4),
 ('ESCROW',         'Escrow / special purpose',      'Xüsusi təyinatlı hesab', 5),
 ('LOAN_SETTLEMENT','Loan settlement account',       'Kredit hesablaşma hesabı', 6),
 ('BUDGET',         'Budget organisation account',   'Büdcə hesabı', 7);

INSERT INTO core.lkp_account_status (code, name_en, name_az, sort_order) VALUES
 ('PENDING_OPENING', 'Pending opening', 'Açılış gözləmədə', 1),
 ('ACTIVE',          'Active',          'Aktiv', 2),
 ('DORMANT',         'Dormant',         'Passiv (hərəkətsiz)', 3),
 ('RESTRICTED',      'Restricted (debit blocked)', 'Məhdudlaşdırılmış', 4),
 ('FROZEN',          'Frozen (all operations blocked)', 'Dondurulmuş', 5),
 ('CLOSED',          'Closed',          'Bağlı', 6);

INSERT INTO core.lkp_holder_role (code, name_en, name_az, sort_order) VALUES
 ('PRIMARY_OWNER',        'Primary owner',          'Əsas sahib', 1),
 ('JOINT_OWNER',          'Joint owner',            'Birgə sahib', 2),
 ('AUTHORISED_SIGNATORY', 'Authorised signatory',   'İmza hüququ olan şəxs', 3),
 ('POWER_OF_ATTORNEY',    'Attorney',               'Etibarnamə üzrə nümayəndə', 4),
 ('LEGAL_GUARDIAN',       'Legal guardian',         'Qəyyum', 5),
 ('BENEFICIARY',          'Beneficiary (in favour of third party)', 'Benefisiar', 6);

INSERT INTO core.lkp_transaction_type (code, name_en, sort_order) VALUES
 ('CASH_DEPOSIT',      'Cash deposit', 1),
 ('CASH_WITHDRAWAL',   'Cash withdrawal', 2),
 ('TRANSFER_IN',       'Incoming transfer', 3),
 ('TRANSFER_OUT',      'Outgoing transfer', 4),
 ('INTERNAL_TRANSFER', 'Transfer between own / on-us accounts', 5),
 ('CARD_PURCHASE',     'Card purchase', 6),
 ('CARD_CASH',         'Card cash withdrawal', 7),
 ('CARD_REFUND',       'Card refund', 8),
 ('FX_CONVERSION',     'Currency conversion', 9),
 ('INTEREST_CREDIT',   'Interest credited', 10),
 ('INTEREST_DEBIT',    'Interest charged', 11),
 ('TAX_WITHHOLDING',   'Tax withheld', 12),
 ('FEE',               'Fee / commission', 13),
 ('LOAN_DISBURSEMENT', 'Loan disbursement', 14),
 ('LOAN_REPAYMENT',    'Loan repayment', 15),
 ('TERM_DEPOSIT_PLACEMENT', 'Term deposit placement', 16),
 ('TERM_DEPOSIT_MATURITY',  'Term deposit maturity / withdrawal', 17),
 ('ENFORCED_DEBIT',    'Enforced debit by court / tax order', 18),
 ('ADJUSTMENT',        'Manual adjustment', 19),
 ('REVERSAL',          'Reversal', 20);

INSERT INTO core.lkp_hold_type (code, name_en, name_az, sort_order) VALUES
 ('CARD_AUTHORISATION', 'Card authorisation block',          'Kart avtorizasiya bloku', 1),
 ('PAYMENT_PENDING',    'Pending outgoing payment',          'Gözləmədə olan ödəniş', 2),
 ('COURT_ORDER',        'Court decision / enforcement officer arrest', 'Məhkəmə qərarı / icra məmurunun həbsi', 3),
 ('TAX_AUTHORITY',      'Tax authority collection order',    'Vergi orqanının sərəncamı', 4),
 ('AML_HOLD',           'AML / sanctions hold',              'AML / sanksiya bloku', 5),
 ('COLLATERAL_LIEN',    'Deposit pledged as collateral',     'Girov qoyulmuş əmanət', 6),
 ('MINIMUM_BALANCE',    'Product minimum balance',           'Minimal qalıq', 7),
 ('OTHER',              'Other',                             'Digər', 99);

INSERT INTO core.lkp_limit_type (code, name_en, sort_order) VALUES
 ('DAILY_CASH_WITHDRAWAL', 'Daily cash withdrawal limit', 1),
 ('DAILY_TRANSFER',        'Daily outgoing transfer limit', 2),
 ('SINGLE_TRANSFER',       'Per-transaction transfer limit', 3),
 ('MONTHLY_TRANSFER',      'Monthly outgoing transfer limit', 4),
 ('DAILY_CARD_PURCHASE',   'Daily card purchase limit', 5),
 ('MIN_BALANCE',           'Minimum balance', 6),
 ('MAX_BALANCE',           'Maximum balance (e.g. simplified-KYC accounts)', 7);

INSERT INTO core.lkp_fee_type (code, name_en, sort_order) VALUES
 ('ACCOUNT_MAINTENANCE', 'Account maintenance fee', 1),
 ('ACCOUNT_OPENING',     'Account opening fee', 2),
 ('CASH_WITHDRAWAL',     'Cash withdrawal commission', 3),
 ('TRANSFER_DOMESTIC',   'Domestic transfer commission', 4),
 ('TRANSFER_INTERNATIONAL', 'International transfer commission', 5),
 ('STATEMENT',           'Statement / certificate fee', 6),
 ('SMS_NOTIFICATION',    'SMS notification fee', 7),
 ('OVERDRAFT',           'Overdraft fee', 8),
 ('DORMANCY',            'Dormant account fee', 9),
 ('OTHER',               'Other', 99);

INSERT INTO core.lkp_frequency (code, name_en, name_az, sort_order) VALUES
 ('DAILY',       'Daily',        'Gündəlik', 1),
 ('WEEKLY',      'Weekly',       'Həftəlik', 2),
 ('MONTHLY',     'Monthly',      'Aylıq', 3),
 ('QUARTERLY',   'Quarterly',    'Rüblük', 4),
 ('SEMI_ANNUAL', 'Semi-annual',  'Yarımillik', 5),
 ('ANNUAL',      'Annual',       'İllik', 6),
 ('AT_MATURITY', 'At maturity',  'Müddətin sonunda', 7),
 ('ONE_OFF',     'One-off',      'Birdəfəlik', 8),
 ('ON_DEMAND',   'On demand',    'Tələb əsasında', 9);
