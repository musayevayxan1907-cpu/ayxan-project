-- crm_db : lookup / code tables
CALL core.create_lookup('lkp_onboarding_status',  'Onboarding case workflow status.');
CALL core.create_lookup('lkp_kyc_status',         'KYC record status (single bank-wide vocabulary).');
CALL core.create_lookup('lkp_due_diligence_level','Customer due-diligence level.');
CALL core.create_lookup('lkp_risk_level',         'Customer AML risk level.');
CALL core.create_lookup('lkp_document_type',      'KYC document type.');
CALL core.create_lookup('lkp_screening_type',     'Screening type.');
CALL core.create_lookup('lkp_screening_list',     'Watch-list source used for screening.');
CALL core.create_lookup('lkp_consent_type',       'Customer consent type.');
CALL core.create_lookup('lkp_pep_category',       'Politically exposed person category.');

INSERT INTO core.lkp_onboarding_status (code, name_en, name_az, sort_order) VALUES
 ('DRAFT',             'Draft',                      'Qaralama', 1),
 ('SUBMITTED',         'Submitted',                  'Təqdim edilib', 2),
 ('DOCUMENTS_PENDING', 'Waiting for documents',      'Sənəd gözlənilir', 3),
 ('KYC_IN_PROGRESS',   'KYC / screening in progress','KYC yoxlaması davam edir', 4),
 ('PENDING_APPROVAL',  'Pending approval',           'Təsdiq gözləyir', 5),
 ('APPROVED',          'Approved',                   'Təsdiqlənib', 6),
 ('COMPLETED',         'Completed - customer / product opened in CBS', 'Tamamlanıb', 7),
 ('REJECTED',          'Rejected',                   'İmtina edilib', 8),
 ('WITHDRAWN',         'Withdrawn by applicant',     'Müraciət geri götürülüb', 9);

INSERT INTO core.lkp_kyc_status (code, name_en, name_az, sort_order) VALUES
 ('PENDING',   'Pending',         'Gözləmədə', 1),
 ('IN_REVIEW', 'In review',       'Yoxlanılır', 2),
 ('APPROVED',  'Approved / verified', 'Təsdiqlənib', 3),
 ('REJECTED',  'Rejected',        'İmtina edilib', 4),
 ('EXPIRED',   'Expired - refresh overdue', 'Müddəti bitib', 5),
 ('SUSPENDED', 'Suspended',       'Dayandırılıb', 6);

INSERT INTO core.lkp_due_diligence_level (code, name_en, name_az, sort_order) VALUES
 ('SIMPLIFIED', 'Simplified due diligence', 'Sadələşdirilmiş yoxlama', 1),
 ('STANDARD',   'Standard due diligence',   'Standart yoxlama', 2),
 ('ENHANCED',   'Enhanced due diligence',   'Gücləndirilmiş yoxlama', 3);

INSERT INTO core.lkp_risk_level (code, name_en, name_az, sort_order) VALUES
 ('LOW',        'Low',        'Aşağı', 1),
 ('MEDIUM',     'Medium',     'Orta', 2),
 ('HIGH',       'High',       'Yüksək', 3),
 ('VERY_HIGH',  'Very high',  'Çox yüksək', 4),
 ('PROHIBITED', 'Prohibited', 'Qadağan', 5);

INSERT INTO core.lkp_document_type (code, name_en, name_az, sort_order) VALUES
 ('NATIONAL_ID_CARD',     'Azerbaijani identity card',            'Şəxsiyyət vəsiqəsi', 1),
 ('PASSPORT_AZ',          'Azerbaijani passport',                 'Azərbaycan Respublikası pasportu', 2),
 ('FOREIGN_PASSPORT',     'Foreign passport',                     'Xarici pasport', 3),
 ('PERMANENT_RESIDENCE',  'Permanent residence permit (DYİ)',     'Daimi yaşamaq icazəsi', 4),
 ('TEMPORARY_RESIDENCE',  'Temporary residence permit (MYİ)',     'Müvəqqəti yaşamaq icazəsi', 5),
 ('BIRTH_CERTIFICATE',    'Birth certificate',                    'Doğum haqqında şəhadətnamə', 6),
 ('STATE_REGISTRATION',   'State registration certificate / extract', 'Dövlət qeydiyyatı haqqında çıxarış', 7),
 ('CHARTER',              'Charter / articles of association',    'Nizamnamə', 8),
 ('TAXPAYER_CERTIFICATE', 'Taxpayer (VÖEN) certificate',          'VÖEN şəhadətnaməsi', 9),
 ('DIRECTOR_APPOINTMENT', 'Decision on appointment of director',  'Direktorun təyinatı haqqında qərar', 10),
 ('UBO_DECLARATION',      'Beneficial ownership declaration',     'Benefisiar mülkiyyətçi bəyannaməsi', 11),
 ('PROOF_OF_ADDRESS',     'Proof of address',                     'Ünvanı təsdiq edən sənəd', 12),
 ('INCOME_PROOF',         'Proof of income / employment certificate', 'Gəlir / iş yerindən arayış', 13),
 ('POWER_OF_ATTORNEY',    'Power of attorney',                    'Etibarnamə', 14),
 ('SIGNATURE_SPECIMEN',   'Signature specimen card',              'İmza nümunəsi kartı', 15),
 ('SELFIE_LIVENESS',      'Selfie / liveness capture',            'Selfi / canlılıq yoxlaması', 16),
 ('QUESTIONNAIRE',        'KYC questionnaire',                    'KYC anketi', 17);

INSERT INTO core.lkp_screening_type (code, name_en, sort_order) VALUES
 ('SANCTIONS',     'Sanctions list screening', 1),
 ('PEP',           'PEP screening', 2),
 ('ADVERSE_MEDIA', 'Adverse media screening', 3),
 ('INTERNAL_BLACKLIST', 'Internal black list', 4);

INSERT INTO core.lkp_screening_list (code, name_en, sort_order) VALUES
 ('UN_CONSOLIDATED', 'UN Security Council consolidated list', 1),
 ('AZ_DOMESTIC',     'Domestic list of the Financial Monitoring Service of Azerbaijan', 2),
 ('EU_CONSOLIDATED', 'EU consolidated financial sanctions list', 3),
 ('OFAC_SDN',        'US OFAC SDN list', 4),
 ('UK_HMT',          'UK HM Treasury consolidated list', 5),
 ('PEP_DATABASE',    'Commercial PEP database', 6),
 ('MEDIA',           'Adverse media provider', 7),
 ('INTERNAL',        'Bank internal list', 8);

INSERT INTO core.lkp_consent_type (code, name_en, name_az, sort_order) VALUES
 ('PERSONAL_DATA',     'Processing of personal data',          'Fərdi məlumatların emalı', 1),
 ('CREDIT_BUREAU',     'Credit bureau / registry inquiry',     'Kredit bürosuna sorğu', 2),
 ('MARKETING',         'Marketing communications',             'Marketinq məlumatları', 3),
 ('DATA_SHARING',      'Sharing data with third parties',      'Məlumatların üçüncü şəxslərə ötürülməsi', 4),
 ('E_STATEMENT',       'Electronic statements and notices',    'Elektron çıxarış', 5),
 ('BIOMETRIC',         'Processing of biometric data',         'Biometrik məlumatların emalı', 6),
 ('E_GOV_DATA_ACCESS', 'Retrieval of data from state registries (e-gov)', 'Dövlət reyestrlərindən məlumat alınması', 7);

INSERT INTO core.lkp_pep_category (code, name_en, sort_order) VALUES
 ('NOT_PEP',         'Not a PEP', 1),
 ('DOMESTIC',        'Domestic PEP', 2),
 ('FOREIGN',         'Foreign PEP', 3),
 ('INTL_ORG',        'Senior official of an international organisation', 4),
 ('FAMILY_MEMBER',   'Family member of a PEP', 5),
 ('CLOSE_ASSOCIATE', 'Close associate of a PEP', 6);
