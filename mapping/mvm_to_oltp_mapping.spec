# MVM -> OLTP mapping specification (input for build_mapping.ps1)
# @domain.table = db.table [+ db.table ...]        primary source table (+ secondary tables searched by the rules)
# attr = [db.][table.]column [| note]               mapped
# attr ~ [db.][table.]column | note                derived from a source column
# attr ~ | note                                    derived without a single source column
# attr x [| reason]                                no_source
# "(map)" in a note = value mapping from the OLTP code list to the MVM valid values

########## CUSTOMER ##########
@customer.party = cbs.customer + cbs.individual_customer + cbs.corporate_customer
cif_number = cif_no
citizenship_country_code = individual_customer.citizenship_country_code
customer_segment = customer_type | (map) INDIVIDUAL/SOLE_PROPRIETOR->retail, LEGAL_ENTITY->corporate, GOVERNMENT->government, FINANCIAL_INSTITUTION->institutional
date_of_birth = individual_customer.date_of_birth
duns_number x | DUNS not used in Azerbaijan; entities identified by VOEN (corporate_customer.voen) - see overrides
incorporation_date = corporate_customer.registration_date
is_pep ~ crm.kyc_record.pep_category | current KYC record (is_current) pep_category <> NOT_PEP
is_sanctioned ~ crm.screening_check.match_status | latest SANCTIONS screening = CONFIRMED_MATCH
kyc_completion_date = crm.kyc_record.approved_at | current KYC record, cast to date
kyc_next_review_date = crm.kyc_record.next_review_due_on | current KYC record
kyc_status = crm.kyc_record.kyc_status | current KYC record; (map) APPROVED->verified, PENDING/IN_REVIEW->pending, EXPIRED->expired, REJECTED->rejected
legal_name = display_name | individuals: last + first + patronymic; entities: corporate_customer.legal_name
lifecycle_status = customer_status | (map); prospects come from crm.prospect -> prospect
national_id_number = individual_customer.fin | FIN (personal identification number) used as national id
nps_score x | NPS survey system out of scope
passport_expiry_date = customer_id_document.expiry_date | document_type IN (PASSPORT_AZ, FOREIGN_PASSPORT), primary document
passport_issuing_country_code = customer_id_document.issuing_country_code | passport document
passport_number = customer_id_document.document_number | passport document (series + number)
preferred_language_code = preferred_language | lower-case ISO 639-1
relationship_end_date = closed_on
relationship_start_date = customer_since
residency_status = is_resident | true->resident, false->non_resident
risk_rating = crm.customer_risk_rating.risk_level | ACTIVE rating; (map) VERY_HIGH->high
tax_identification_number = corporate_customer.voen | entities: VOEN; individuals: individual_customer.voen, else fin
lei_registry_id ~ corporate_customer.lei_code | resolve reference.lei_registry by LEI

@customer.individual_profile = cbs.individual_customer + cbs.customer
annual_income_amount ~ monthly_income_amount | x 12
biometric_authentication_enabled_flag = chn.digital_user.biometric_enabled | any active digital user of the customer (by cif_no)
credit_bureau_reporting_consent_flag ~ crm.consent.consent_type | GRANTED consent of type CREDIT_BUREAU exists
customer_segment = crm.customer_segment_assignment.segment_id | current primary assignment -> crm.segment.segment_code; (map)
data_sharing_consent_flag ~ crm.consent.consent_type | GRANTED consent of type DATA_SHARING exists
digital_banking_enrollment_date = chn.digital_user.enrolled_at | earliest enrolment, cast to date
digital_banking_enrollment_flag ~ chn.digital_user.user_status | ACTIVE digital user exists
education_level = education_level | (map)
employer_name = employer_name
employment_status = employment_status | (map)
kyc_refresh_due_date = crm.kyc_record.next_review_due_on | current KYC record
marital_status = marital_status | (map)
marketing_consent_date = crm.consent.granted_at | consent_type = MARKETING, cast to date
marketing_consent_flag ~ crm.consent.consent_status | GRANTED MARKETING consent exists
mobile_app_user_flag ~ chn.digital_session.digital_application_id | session on an IOS / ANDROID application exists
nps_score x | NPS survey system out of scope
nps_survey_date x | NPS survey system out of scope
number_of_dependents = number_of_dependents
occupation_code x | occupation captured as free text only
occupation_description = occupation
pep_classification = crm.kyc_record.pep_category | current KYC record; (map)
pep_flag ~ crm.kyc_record.pep_category | pep_category <> NOT_PEP
preferred_contact_method ~ customer_contact.contact_type | type of the primary NOTIFICATION contact
preferred_language = customer.preferred_language
profile_created_timestamp = created_at
profile_status = customer.customer_status | (map)
profile_updated_timestamp = updated_at
risk_rating = crm.customer_risk_rating.risk_level | ACTIVE rating; (map)
risk_rating_date = crm.customer_risk_rating.rated_at | ACTIVE rating, cast to date
tax_identification_number = fin | VOEN if present (individual entrepreneurs), else FIN
tax_residency_countries = customer.tax_residence_country_code | single country in source
us_person_flag ~ citizenship_country_code | 'USA' in citizenship / second citizenship (FATCA indicator)

@customer.corporate_profile = cbs.corporate_customer + cbs.customer
annual_revenue_band ~ annual_revenue_amount | banding of annual_revenue_amount
crs_jurisdiction_of_tax_residence = customer.tax_residence_country_code
crs_reportable_flag ~ customer.tax_residence_country_code | tax residence outside AZE in a CRS jurisdiction
employee_count_band ~ employee_count | banding (1-10, 11-50, ...)
fatca_classification x | FATCA classification not captured (US-specific) - see overrides
incorporation_date = registration_date
internal_credit_rating = los.credit_review.new_internal_rating | latest APPROVED credit review of the customer
kyc_completion_date = crm.kyc_record.approved_at | current KYC record, cast to date
kyc_next_review_date = crm.kyc_record.next_review_due_on | current KYC record
operating_address_line_1 = customer_address.address_line_1 | address_type = OPERATING
operating_address_line_2 = customer_address.address_line_2 | address_type = OPERATING
operating_city = customer_address.city | address_type = OPERATING
operating_country_code = customer_address.country_code | address_type = OPERATING
operating_postal_code = customer_address.postal_code | address_type = OPERATING
operating_state_province = customer_address.region_code | address_type = OPERATING; name from mdm.admin_region
publicly_listed_flag = is_publicly_listed
registered_address_line_1 = customer_address.address_line_1 | address_type = LEGAL
registered_address_line_2 = customer_address.address_line_2 | address_type = LEGAL
registered_city = customer_address.city | address_type = LEGAL
registered_country_code = registration_country_code
registered_postal_code = customer_address.postal_code | address_type = LEGAL
registered_state_province = customer_address.region_code | address_type = LEGAL; name from mdm.admin_region
registration_number = state_registration_no
stock_ticker_symbol x
tax_identification_number = voen
ubo_flag ~ customer_relationship.relationship_type | at least one UBO relationship recorded
parent_party_id ~ customer_relationship.related_customer_id | parent company: relationship_type = PARENT_COMPANY
primary_corporate_party_id ~ customer_id | surrogate key of the entity's own party

@customer.kyc_record = crm.kyc_record + crm.customer_risk_rating
adverse_media_screening_date = crm.screening_check.screened_at | latest ADVERSE_MEDIA screening
adverse_media_screening_result = crm.screening_check.match_status | latest ADVERSE_MEDIA screening; (map)
aml_risk_rating = crm.customer_risk_rating.risk_level | rating linked to the KYC record; (map)
beneficial_ownership_verification_date x | only the flag is captured
cdd_completion_status ~ kyc_status | (map) APPROVED->completed, IN_REVIEW->in_progress, PENDING->not_started
customer_risk_profile ~ due_diligence_level | combination of due_diligence_level and risk_level
edd_completion_date ~ approved_at | when due_diligence_level = ENHANCED
edd_completion_status ~ kyc_status | when due_diligence_level = ENHANCED, else not_applicable
edd_required_flag ~ due_diligence_level | = ENHANCED
jurisdiction_risk_score = crm.customer_risk_rating.geography_score
kyc_documentation_complete = documentation_complete
kyc_status = kyc_status | (map)
last_review_date = last_review_on
last_sar_filing_date ~ crm.kyc_review_event.completed_at | latest review with str_filed = true (STR to the Financial Monitoring Service)
next_review_date = next_review_due_on
overall_risk_score = crm.customer_risk_rating.risk_score
pep_screening_date = crm.screening_check.screened_at | latest PEP screening
pep_screening_result = crm.screening_check.match_status | latest PEP screening; (map)
prior_risk_rating ~ crm.customer_risk_rating.risk_level | previous (SUPERSEDED) rating
product_service_risk_score = crm.customer_risk_rating.product_channel_score
regulatory_reporting_flag ~ crm.kyc_review_event.str_filed | any STR filed
relationship_risk_score = crm.customer_risk_rating.customer_type_score
review_outcome = crm.kyc_review_event.review_outcome | latest review; (map)
review_trigger_type = review_trigger | (map)
risk_rating_rationale = crm.customer_risk_rating.override_reason | populated for manual overrides only
source_of_funds_verified = source_of_funds_verified
source_of_wealth_verified = source_of_wealth_verified
transaction_risk_score = crm.customer_risk_rating.behaviour_score

@customer.party_address = cbs.customer_address
address_line_3 x
contact_type x | MVM modelling defect: contact attributes on the address table - contacts are in cbs.customer_contact
contact_value x | MVM modelling defect: contact attributes on the address table - contacts are in cbs.customer_contact
do_not_call x | captured per contact point (cbs.customer_contact.do_not_contact)
do_not_mail x
effective_date = valid_from
expiry_date = valid_to
geographic_risk_score ~ crm.customer_risk_rating.geography_score | customer-level geography score
opt_in_estatements ~ crm.consent.consent_type | GRANTED E_STATEMENT consent
opt_in_marketing ~ crm.consent.consent_type | GRANTED MARKETING consent
party_address_status ~ valid_to | active when valid_to is null and not deleted
regulatory_notification_flag x
state_province = region_code | region name from mdm.admin_region
tax_domicile_flag x
usage_context = address_type | (map) LEGAL/REGISTRATION->legal, MAILING->correspondence, ACTUAL->service, WORK->service
verification_date = verified_on
verification_method = verification_method | (map)

@customer.party_contact = cbs.customer_contact + cbs.customer
area_code ~ contact_value | parsed from the E.164 number
bounce_count x
contact_preference_rank x
contact_purpose = contact_purpose | (map)
contact_status ~ valid_to | from valid_to / is_verified / is_deleted
do_not_call = do_not_contact | phone contact types
do_not_email = do_not_contact | EMAIL contact type
do_not_mail x
effective_from_date = valid_from
effective_to_date = valid_to
extension x
language_code = customer.preferred_language | lower-case
last_bounce_date x
last_contact_date ~ chn.interaction.started_at | latest OUTBOUND interaction with the customer
opt_in_estatements ~ crm.consent.consent_type | GRANTED E_STATEMENT consent
opt_in_estatements_date = crm.consent.granted_at | consent_type = E_STATEMENT
opt_in_marketing ~ crm.consent.consent_type | GRANTED MARKETING consent
opt_in_marketing_date = crm.consent.granted_at | consent_type = MARKETING
time_zone x
verification_date = verified_at | cast to date
verification_method = verification_method | (map)

@customer.party_document = crm.party_document
collection_date = created_at | cast to date
confidentiality_level x
destruction_eligible_date = retention_until
document_format = file_format | lower-case
document_language x
document_size_kb = file_size_kb
document_storage_uri = storage_uri
is_primary_identity_document ~ document_type | identity document types (ID card, passports, DYI / MYI)
last_review_date = verified_at | cast to date
notes x
regulatory_reporting_flag x
retention_period_years ~ retention_until | years between created_at and retention_until
review_due_date ~ expiry_date | re-collection due at document expiry
translation_required_flag x
translation_status x
verification_date = verified_at | cast to date
verification_method = verification_method | (map)
verification_status = verification_status | (map)

@customer.relationship_hierarchy = cbs.customer_relationship
consolidated_exposure_flag x
control_indicator = is_controlling
cross_sell_eligibility_flag x
effective_date = valid_from
expiry_date = valid_to
hierarchy_level ~ | recursive walk of PARENT_COMPANY / SUBSIDIARY relationships
is_active ~ relationship_status | = ACTIVE
kyc_last_review_date = crm.kyc_record.last_review_on | related party's current KYC record
kyc_next_review_date = crm.kyc_record.next_review_due_on | related party's current KYC record
kyc_verification_status = crm.kyc_record.kyc_status | related party; (map)
notes x
ownership_percentage = ownership_percent
pep_indicator ~ crm.kyc_record.pep_category | related party pep_category <> NOT_PEP
relationship_direction ~ relationship_type | hierarchical for ownership / group types, bilateral otherwise
relationship_source_code x
relationship_status = relationship_status | (map)
risk_rating = crm.customer_risk_rating.risk_level | related party ACTIVE rating
role_a ~ relationship_type | role of the subject customer implied by relationship_type
role_b = relationship_type | (map)
sanctions_last_screened_date = crm.screening_check.screened_at | related party, latest SANCTIONS screening
sanctions_screening_status = crm.screening_check.match_status | related party; (map)
supporting_document_reference = authority_document_ref

@customer.segment = crm.segment + crm.customer_segment_assignment
assignment_method = customer_segment_assignment.assignment_method | (map)
assignment_timestamp = customer_segment_assignment.assigned_at
aum_threshold_max = max_relationship_balance_azn
aum_threshold_min = min_relationship_balance_azn
campaign_eligibility_flag x
comments = customer_segment_assignment.reason
criteria = description
effective_date = customer_segment_assignment.valid_from
expiry_date = customer_segment_assignment.valid_to
is_current ~ customer_segment_assignment.valid_to | valid_to is null
last_review_date x
model_run_reference x
next_review_date x
nps_score x | NPS survey system out of scope
override_flag ~ customer_segment_assignment.assignment_method | = MANUAL
override_rationale = customer_segment_assignment.reason | when assignment_method = MANUAL
previous_segment_code ~ customer_segment_assignment.segment_id | previous assignment's segment_code
record_status = segment_status | (map)
regulatory_classification ~ customer_type_scope | (map)
revenue_threshold_max = max_annual_revenue_azn
revenue_threshold_min = min_annual_revenue_azn
risk_rating = crm.customer_risk_rating.risk_level | ACTIVE rating of the assigned customer
sub_segment x
transition_date = customer_segment_assignment.valid_from
transition_reason = customer_segment_assignment.reason
party_id ~ customer_segment_assignment.cif_no | MVM segment is per party: resolve party by cif_no
threshold_currency_id ~ | thresholds are held in AZN (constant)

@customer.party_segment_assignment = crm.customer_segment_assignment + crm.segment + cbs.customer
approval_date x
assignment_date = valid_from
assignment_method = assignment_method | (map)
assignment_reason = reason
assignment_status ~ valid_to | active when valid_to is null and not deleted
assignment_timestamp = assigned_at
campaign_eligibility_flag x
comments = reason
confidence_level x
effective_date = valid_from
expiry_date = valid_to
geographic_region ~ cbs.customer_address.region_code | region of the primary address
is_current ~ valid_to | valid_to is null
model_name x
model_run_reference x
model_score x
model_version x
priority_rank x
review_date x
review_frequency_months x
risk_rating = crm.customer_risk_rating.risk_level | ACTIVE rating; (map)
segment_tier x
service_level = segment.service_level | (map)
transition_date = valid_from
transition_reason = reason

@customer.onboarding_case = crm.onboarding_case + crm.kyc_record
application_date = submitted_at | cast to date
application_timestamp = submitted_at
beneficial_owner_verified_flag = kyc_record.beneficial_ownership_verified
case_number = case_no
case_status = case_status | (map)
completion_date = completed_at | cast to date
credit_check_status ~ los.credit_bureau_inquiry.response_status | for credit products; latest inquiry of the applicant
credit_score = los.credit_bureau_inquiry.credit_score | latest inquiry of the applicant
crs_status x
customer_segment = crm.customer_segment_assignment.segment_id | current primary segment code
document_checklist_complete_flag = kyc_record.documentation_complete
expected_account_balance x
expected_monthly_transaction_volume = expected_monthly_turnover_amount
fatca_status x | FATCA status not captured (US-specific) - see overrides
kyc_completion_date = kyc_record.approved_at | cast to date
kyc_status = kyc_record.kyc_status | (map)
onboarding_type = onboarding_type | (map)
priority_level = priority | (map)
rejection_date = crm.onboarding_case_status_history.changed_at | new_status = REJECTED
rejection_reason_description = rejection_reason
risk_rating = crm.customer_risk_rating.risk_level | rating created during onboarding
sla_breach_flag ~ sla_due_at | completed_at (or now) > sla_due_at
sla_target_completion_date = sla_due_at | cast to date
stage_entry_timestamp = crm.onboarding_step.started_at | current (latest started) step
withdrawal_date = crm.onboarding_case_status_history.changed_at | new_status = WITHDRAWN
workflow_stage = crm.onboarding_step.step_code | current step; (map)

@customer.kyc_review_event = crm.kyc_review_event + crm.kyc_record
adverse_media_findings_flag ~ crm.screening_check.match_status | ADVERSE_MEDIA CONFIRMED_MATCH within the review window
beneficial_ownership_verified_flag = kyc_record.beneficial_ownership_verified
documents_reviewed_count ~ crm.party_document.verified_at | documents verified within the review window
documents_updated_count ~ crm.party_document.created_at | documents collected within the review window
edd_completion_date ~ kyc_record.approved_at | when due_diligence_level = ENHANCED
edd_required_flag ~ kyc_record.due_diligence_level | = ENHANCED
escalation_reason = trigger_reason | when review_status = ESCALATED
next_review_due_date = kyc_record.next_review_due_on
pep_status = kyc_record.pep_category | (map)
regulatory_mandate_reference x
relationship_exit_date = completed_at | when review_outcome = RELATIONSHIP_EXITED, cast to date
relationship_exit_reason = notes | when review_outcome = RELATIONSHIP_EXITED
review_completion_timestamp = completed_at
review_date = started_at | cast to date
review_frequency_months ~ risk_level_after | review-frequency policy per risk level
review_notes = notes
review_outcome = review_outcome | (map)
review_reference_number = review_ref
review_scope = review_type | (map) PERIODIC->full, TRIGGERED->targeted, EDD->full, EXIT->limited
review_start_timestamp = started_at
review_status = review_status | (map)
risk_rating_change_flag ~ risk_level_after | risk_level_before <> risk_level_after
sar_filed_flag = str_filed | STR to the Financial Monitoring Service
sar_reference_number = str_reference
source_of_funds_verified_flag = kyc_record.source_of_funds_verified
source_of_wealth_verified_flag = kyc_record.source_of_wealth_verified
trigger_reason = trigger_reason
resulting_risk_rating_id ~ crm.customer_risk_rating.customer_risk_rating_id | rating ACTIVE at review completion

@customer.party_relationship = cbs.customer_relationship + los.application_party
aml_risk_rating = crm.customer_risk_rating.risk_level | related party ACTIVE rating; (map)
approval_date x
approval_status x
approved_by x
document_type ~ relationship_type | (map) POWER_OF_ATTORNEY->power_of_attorney, AUTHORISED_SIGNATORY->authorization_letter
effective_date = valid_from
expiry_date = valid_to
is_active ~ relationship_status | = ACTIVE
kyc_next_review_date = crm.kyc_record.next_review_due_on | related party
kyc_verification_date = crm.kyc_record.approved_at | related party, cast to date
kyc_verification_status = crm.kyc_record.kyc_status | related party; (map)
notes x
pep_flag ~ crm.kyc_record.pep_category | related party pep_category <> NOT_PEP
relationship_limit_amount = los.guarantee.guaranteed_amount | guarantor relationships
relationship_percentage = ownership_percent | co-borrowers: los.application_party.liability_share_percent
relationship_role_a = relationship_type | (map); loan roles from los.application_party.party_role
relationship_role_b ~ relationship_type | counter-role implied by relationship_type
relationship_source x
relationship_status = relationship_status | (map)
relationship_strength x
sanctions_screening_date = crm.screening_check.screened_at | related party, latest SANCTIONS screening
sanctions_screening_status = crm.screening_check.match_status | related party; (map)
supporting_document_reference = authority_document_ref
termination_date = valid_to | when relationship_status = TERMINATED
termination_reason x

@customer.party_identifier = cbs.customer_id_document + cbs.individual_customer
confidentiality_level x
deduplication_key ~ document_number | normalised document_type + series + number
effective_date = issue_date
identifier_status = document_status | (map)
identifier_value = document_number | plus FIN / VOEN rows unioned from cbs.individual_customer / cbs.corporate_customer
issuing_authority = issuing_authority
issuing_country_code = issuing_country_code
last_updated_by = updated_by
notes x
priority_rank x
regulatory_reporting_flag x
source_system_identifier = customer_id_document_id
usage_context ~ document_type | (map) identity / tax / registration
verification_date = verified_on
verification_method = verification_source | (map)
verification_source = verification_source

@customer.risk_rating = crm.customer_risk_rating + crm.kyc_record
adverse_information_risk_score x
adverse_media_flag ~ crm.screening_check.match_status | ADVERSE_MEDIA CONFIRMED_MATCH
adverse_media_summary = crm.screening_check.decision_note | latest ADVERSE_MEDIA screening
approval_date x | approver captured (approved_by) but not the approval date
cdd_tier_required = kyc_record.due_diligence_level | (map)
customer_type_risk_score = customer_type_score
edd_required_flag ~ kyc_record.due_diligence_level | = ENHANCED
effective_date = valid_from
expiry_date = valid_to
geographic_risk_score = geography_score
kyc_review_frequency_months ~ risk_level | review-frequency policy per risk level
next_review_date = kyc_record.next_review_due_on
notes x
overall_risk_score = risk_score
override_approval_date x
override_indicator = is_override
override_justification = override_reason
pep_status = kyc_record.pep_category | (map)
prior_risk_tier ~ risk_level | previous (SUPERSEDED) rating of the customer
product_service_risk_score = product_channel_score
rating_date = rated_at | cast to date
rating_methodology = methodology | (map)
rating_rationale x
rating_reference_number = rating_ref
rating_status = rating_status | (map)
regulatory_reporting_flag x
relationship_exit_consideration_flag x
risk_tier_change_date ~ rated_at | rated_at of the rating where risk_level changed
risk_tier_change_reason x
sanctions_last_screened_date = crm.screening_check.screened_at | latest SANCTIONS screening
sanctions_screening_status = crm.screening_check.match_status | latest SANCTIONS screening; (map)
sar_filing_consideration_flag x
transaction_behavior_risk_score = behaviour_score

@customer.account_holder = cbs.account_holder
approval_date x
beneficiary_allocation_percentage = ownership_percent | holder_role = BENEFICIARY
beneficiary_type x
effective_date = valid_from
expiry_date = valid_to
ownership_percentage = ownership_percent
ownership_role = holder_role | (map)
relationship_status = holder_status | (map)
signing_authority_level = signing_authority | (map)
signing_authority_limit_amount = signing_limit_amount

########## ACCOUNT ##########
@account.deposit_account = cbs.account + cbs.deposit_product
account_number = account_no
account_status = account_status | (map)
account_type = account_type | (map)
aml_risk_rating = crm.customer_risk_rating.risk_level | primary owner's ACTIVE rating; (map)
amount_escheated x | escheatment (US unclaimed property) not applicable in Azerbaijan - see overrides
atm_withdrawal_limit = account_limit.limit_amount | limit_type = DAILY_CASH_WITHDRAWAL
available_balance = account_balance.available_balance | latest EOD snapshot
closing_date = closed_on
compounding_frequency ~ deposit_product.interest_capitalisation | with deposit_product.interest_payment_frequency
crs_reportable_flag ~ cbs.customer.tax_residence_country_code | holder tax residence outside AZE in a CRS jurisdiction
current_balance = account_balance.ledger_balance | latest EOD snapshot
daily_transfer_limit = account_limit.limit_amount | limit_type = DAILY_TRANSFER
daily_withdrawal_limit = account_limit.limit_amount | limit_type = DAILY_CASH_WITHDRAWAL
dormancy_classification_date = dormant_since
dormancy_period_months x
escheatment_filing_date x | escheatment not applicable in Azerbaijan - see overrides
fatca_status x | FATCA status not captured (US-specific) - see overrides
fdic_coverage_category ~ is_adif_insured | ADIF (Azerbaijan Deposit Insurance Fund) replaces FDIC - see overrides
fdic_insured_flag = is_adif_insured | ADIF insurance replaces FDIC - see overrides
interest_accrual_method ~ deposit_product.day_count_convention | with interest_capitalisation (simple / compound)
last_activity_date = last_customer_activity_on
last_statement_date = statement.period_end | latest statement
opening_date = opened_on
overdraft_limit = overdraft_facility.approved_limit_amount | ACTIVE overdraft
overdraft_opt_in_status ~ overdraft_facility.facility_status | ACTIVE overdraft -> opted_in
overdraft_protection_source ~ overdraft_facility.los_facility_no | line_of_credit when linked to a LOS facility, else none
ownership_type ~ account_holder.holder_role | joint when more than one owner
regulatory_classification ~ account_type | (map) CURRENT/CARD->transaction_account, SAVINGS->savings_deposit, TERM_DEPOSIT->time_deposit
statement_cycle = statement_frequency | (map)
tax_reporting_status x | US tax status not applicable
institution_bic_directory_id ~ | bank's own BIC (constant)

@account.holder = cbs.account_holder + cbs.customer
aml_risk_rating = crm.customer_risk_rating.risk_level | holder's ACTIVE rating; (map)
aml_risk_rating_date = crm.customer_risk_rating.rated_at | cast to date
beneficiary_allocation_percentage = ownership_percent | holder_role = BENEFICIARY
beneficiary_designation_date = valid_from | holder_role = BENEFICIARY
beneficiary_relationship x
beneficiary_revocation_date = valid_to | holder_role = BENEFICIARY
beneficiary_type ~ customer.customer_type | holder_role = BENEFICIARY; (map)
designation_date = valid_from
effective_date = valid_from
expiry_date = valid_to
fdic_insurance_category x | FDIC categories not applicable; ADIF flag at account level - see overrides
notification_preference ~ customer_contact.contact_type | primary NOTIFICATION contact
ownership_percentage = ownership_percent
ownership_role = holder_role | (map)
pep_status = crm.kyc_record.pep_category | (map)
relationship_status = holder_status | (map)
revocation_date = valid_to
sanctions_screening_date = crm.screening_check.screened_at | latest SANCTIONS screening of the holder
sanctions_screening_status = crm.screening_check.match_status | (map)
signing_authority_level = signing_authority | (map)
signing_authority_limit_amount = signing_limit_amount
source_system_record_reference = account_holder_id
statement_delivery_preference = account.statement_delivery | (map)
supporting_documentation_reference = authority_document_ref
tax_id_number = individual_customer.fin | individuals: FIN; entities: corporate_customer.voen
tax_id_type ~ customer.customer_type | FIN for individuals, VOEN for entities and individual entrepreneurs
tax_reporting_status x | US tax status not applicable
termination_reason x
w9_w8_form_received_date x | US IRS forms not applicable - see overrides

@account.balance = cbs.account_balance + cbs.account
available_overdraft ~ overdraft_used_amount | overdraft_facility.approved_limit_amount - overdraft_used_amount
balance_status = account.account_status | status valid on balance_date (account_status_history); (map)
collateral_pledged_amount = account_hold.amount | ACTIVE holds with hold_type = COLLATERAL_LIEN
collected_balance x | cheque float not applicable
escheatment_eligible_flag x | escheatment not applicable in Azerbaijan
fdic_insured_amount ~ ledger_balance_azn | min(balance, ADIF coverage limit) - ADIF replaces FDIC
float_balance x | cheque float not applicable
hold_balance = blocked_amount
interest_bearing_balance ~ ledger_balance | balance of interest-bearing products
last_transaction_date ~ account_transaction.booking_date | max booking_date up to balance_date
maximum_balance ~ ledger_balance | max over the period
minimum_balance ~ ledger_balance | min over the period
minimum_balance_threshold_breach_flag ~ account_limit.limit_amount | ledger_balance < MIN_BALANCE limit
overdraft_balance = overdraft_used_amount
overdraft_limit = overdraft_facility.approved_limit_amount | ACTIVE overdraft
pending_credits ~ account_transaction.amount | PENDING credit postings
pending_debits ~ account_transaction.amount | PENDING debit postings
reconciliation_status x
reserve_requirement_balance x
snapshot_timestamp = created_at
uninsured_amount ~ ledger_balance_azn | balance above the ADIF coverage limit

@account.account_transaction = cbs.account_transaction + cbs.account
ach_trace_number x | US ACH not applicable; domestic clearing reference via pay.payment_message - see overrides
aml_alert_flag x | AML alerting is in the out-of-scope compliance domain
aml_risk_score x | AML alerting is in the out-of-scope compliance domain
balance_after_transaction = balance_after
card_authorization_code = pay.card_transaction.authorisation_code | via source_reference when source_system = CARD
counterparty_account_number = counterparty_iban
ctr_reportable_flag = pay.payment_order.is_fms_reportable | via source_reference; Financial Monitoring Service threshold reporting replaces US CTR
fee_amount ~ account_fee.net_amount | via account_fee_ref
gl_account_code = gl_code
hold_amount ~ account_hold.amount | hold with the same source_reference
hold_release_date ~ account_hold.released_at | hold with the same source_reference
interest_amount ~ amount | when transaction_type = INTEREST_CREDIT
merchant_category_code = pay.card_transaction.mcc | via source_reference when source_system = CARD
posting_date = booking_date
posting_timestamp = posted_at
reference_number = transaction_ref
reversal_flag = is_reversal
settlement_date = value_date
transaction_date = posted_at | cast to date
transaction_status = transaction_status | (map)
type_code = debit_credit | with transaction_type; (map)
wire_imad x | Fedwire IMAD not applicable - see overrides
wire_omad x | Fedwire OMAD not applicable - see overrides
disbursement_id ~ source_reference | source_system = LOS (disbursement_ref)
drawdown_id ~ source_reference | source_system = LOS (disbursement_ref)
repayment_id ~ source_reference | source_system = LOS (repayment_ref)
instruction_id ~ source_reference | source_system = PAY (payment_order_ref)
payment_transaction_id ~ source_reference | source_system = PAY (payment_order_ref)
fx_transaction_id ~ source_reference | PAY payment_order.fx_conversion_id of the referenced order
originating_session_id ~ source_reference | PAY payment_order.session_ref of the referenced order
exchange_rate_id ~ exchange_rate | mdm exchange rate for currency_code and booking_date
reversed_transaction_account_transaction_id ~ reversed_transaction_ref | resolve by transaction_ref

@account.statement = cbs.statement + cbs.account
annual_percentage_yield ~ account.interest_rate | APY from the contract rate and capitalisation
archival_date x
archival_status x
average_daily_balance ~ account_balance.ledger_balance | average over the statement period
bic ~ | bank's own BIC (constant)
cycle_code = account.statement_frequency
delivery_status = delivery_status | (map)
delivery_timestamp = delivered_at
escheatment_warning_flag x | escheatment not applicable in Azerbaijan
format x
generated_timestamp = generated_at
iban = account.iban
language = language_code | lower-case
maximum_balance ~ account_balance.ledger_balance | max over the statement period
minimum_balance ~ account_balance.ledger_balance | min over the statement period
notice_of_change_flag x
overdraft_count ~ account_balance.overdraft_used_amount | days with overdraft usage in the period
overdraft_fees ~ account_fee.net_amount | OVERDRAFT fees in the period
period_end_date = period_end
period_start_date = period_start
reg_dd_disclosure_flag x | US Regulation DD not applicable
reg_e_disclosure_flag x | US Regulation E not applicable
statement_date = generated_at | cast to date
statement_number = statement_no
statement_type = statement_type | (map)
suppression_flag ~ delivery_status | = SUPPRESSED
suppression_reason x
viewed_timestamp x

@account.interest_accrual = cbs.interest_accrual + cbs.account + cbs.deposit_product
accrual_basis_code = day_count_convention | (map)
accrual_method ~ deposit_product.interest_capitalisation | compound when capitalised, else simple
accrual_reversal_reason x
accrual_status = accrual_status | (map)
accrued_interest_amount = accrued_amount
branch_code = account.branch_code
calculation_timestamp = created_at
cumulative_accrued_interest = cumulative_accrued
interest_payable_gl_account x
interest_posting_frequency = deposit_product.interest_payment_frequency
last_interest_payment_date ~ account_transaction.booking_date | last INTEREST_CREDIT posting
net_interest_amount ~ accrued_amount | accrued_amount - withholding_tax_amount
next_interest_payment_date ~ deposit_product.interest_payment_frequency | next payment date per frequency
posted_timestamp ~ updated_at | when accrual_status = POSTED
product_code = deposit_product.product_code
regulatory_reporting_flag x
tax_reporting_flag ~ withholding_tax_amount | > 0
year_basis_days ~ day_count_convention | 365 / 360 / actual
interest_rate_id ~ product_interest_rate.product_interest_rate_id | grid row applicable on accrual_date

@account.account_fee = cbs.account_fee + cbs.fee_schedule + cbs.account + cbs.deposit_product
assessment_date = assessed_on
assessment_timestamp = created_at
billing_cycle = fee_schedule.charge_frequency
branch_code = account.branch_code
customer_notification_flag x
disclosure_statement_text x
dispute_flag x
fee_description = fee_schedule.fee_name
gl_account_code x
line_of_business ~ cbs.customer.customer_type | (map) INDIVIDUAL->RETAIL, LEGAL_ENTITY->COMMERCIAL
net_fee_amount = net_amount
notification_channel x
product_code = deposit_product.product_code
regulatory_disclosure_required_flag x
revenue_recognition_date ~ assessed_on | when fee_status = CHARGED
reversal_date ~ updated_at | when fee_status = REVERSED
reversal_flag ~ fee_status | = REVERSED
reversal_reason_code x
type_code = fee_schedule.fee_type | (map)
waiver_flag ~ waived_amount | > 0
waiver_reason_code x
waiver_reason_description = waiver_reason
waiver_timestamp x

@account.hold = cbs.account_hold
actual_release_date = released_at | cast to date
actual_release_timestamp = released_at
beneficiary_name x
beneficiary_reference x
check_amount x | cheques not used
check_serial_number x | cheques not used
court_case_number = legal_document_no | hold_type = COURT_ORDER
court_jurisdiction = placing_authority | hold_type = COURT_ORDER
customer_notification_sent x
dispute_date x
dispute_flag x
dispute_resolution_date x
expected_release_date = expected_release_on
expiration_action x
hold_status = hold_status | (map)
hold_type = hold_type | (map)
internal_notes = reason
is_current_record ~ is_deleted | not deleted
notification_date x
notification_method x
partial_release_allowed x
placement_date = placed_at | cast to date
placement_timestamp = placed_at
priority x
reason_code = hold_type | (map)
reason_narrative = reason
record_effective_date = placed_at | cast to date
record_end_date = released_at | cast to date
reference_number = hold_ref
regulatory_basis = legal_document_no
remaining_hold_amount ~ amount | amount - released_amount
source_system_code = source_system
instruction_id ~ source_reference | source_system = PAY (payment_order_ref)
loan_account_id ~ source_reference | source_system = LOS (loan_account_no)

@account.overdraft_facility = cbs.overdraft_facility + cbs.account + cbs.deposit_product
approval_date = approved_on
auto_repayment_enabled x
cancellation_date ~ updated_at | when facility_status = CANCELLED
created_timestamp = created_at
current_utilization_amount = account_balance.overdraft_used_amount | latest EOD snapshot
daily_fee_cap_amount x
effective_date = effective_from
facility_type ~ los_facility_no | linked_credit_line when linked to a LOS facility, else standard
interest_calculation_method x
last_usage_date ~ account_balance.overdraft_used_amount | last date with usage > 0
lifetime_usage_count ~ account_balance.overdraft_used_amount | number of usage episodes
minimum_transfer_amount x
monthly_fee_cap_amount x
notification_preference x
opt_in_date = effective_from
opt_in_status ~ facility_status | ACTIVE -> opted_in
opt_out_date x
overdraft_facility_status = facility_status | (map)
overdraft_fee_amount = fee_amount
protection_source_type ~ los_facility_no | line_of_credit when linked to a LOS facility
risk_rating x
transfer_fee_amount x
transfer_increment_amount x
credit_application_id ~ los.facility.credit_application_id | via los_facility_no

@account.account_limit = cbs.account_limit
aml_threshold_flag x
amount = limit_amount
approval_authority x
approval_timestamp x
breach_action_code = breach_action | (map)
customer_requested_flag = is_customer_requested
effective_date = valid_from
expiry_date = valid_to
fraud_prevention_flag x
last_reset_timestamp ~ reset_frequency | start of the current reset period
last_utilization_timestamp ~ account_transaction.posted_at | last posting counted against the limit
limit_description = limit_type | description from lkp_limit_type
limit_status = limit_status | (map)
modified_by = updated_by
notification_channel x
notification_threshold_amount x
override_flag x
override_reason x
reset_frequency_code = reset_frequency | (map)
risk_category x
type_code = limit_type | (map)
utilization_amount ~ account_transaction.amount | sum of postings in the current period
utilization_count ~ account_transaction.amount | count of postings in the current period

@account.status_history = cbs.account_status_history + cbs.account
aml_review_required_flag x
authorizing_officer_name = changed_by
balance_at_transition ~ account_balance.ledger_balance | balance on the date of changed_at
comments = change_reason
compliance_hold_flag ~ account_hold.hold_type | ACTIVE AML_HOLD at changed_at
currency_code = account.currency_code
customer_notification_sent_flag x
dormancy_period_days ~ account.dormant_since | days since dormant_since
effective_timestamp = changed_at
hold_authority ~ account_hold.placing_authority | hold placed at the transition
hold_reference_number ~ account_hold.hold_ref | hold placed at the transition
last_transaction_date = account.last_customer_activity_on
new_status = new_status | (map)
notification_method x
notification_timestamp x
previous_status = previous_status | (map)
reason_code x
reason_description = change_reason
regulatory_reporting_flag x
reversal_flag x
reversal_reference_code x
supporting_document_reference x

@account.interest_rate = cbs.product_interest_rate + cbs.deposit_product
accrual_method = deposit_product.day_count_convention | (map)
base_rate ~ mdm.benchmark_rate_fixing.rate_percent | latest fixing of benchmark_code
compounding_frequency ~ deposit_product.interest_capitalisation | with interest_payment_frequency
created_by_user = created_by
effective_date = effective_from
expiry_date = effective_to
ftp_rate x
interest_payment_frequency = deposit_product.interest_payment_frequency | (map)
is_tax_advantaged x
maximum_balance_cap = balance_to_amount
minimum_balance_requirement = balance_from_amount
nim_contribution_bps x
product_code = deposit_product.product_code
promotional_expiry_date = effective_to | when is_promotional
rate_approval_authority x
rate_approval_date x
rate_ceiling x
rate_change_frequency x
rate_change_reason x
rate_floor x
rate_status ~ effective_to | active / expired from the effective dates
rate_type = rate_type | (map)
regulatory_disclosure_text x
relationship_bonus_bps x
relationship_pricing_eligible x
tax_withholding_rate x
tier_apr = interest_rate
tier_apy ~ interest_rate | APY from rate and capitalisation
tier_maximum_balance = balance_to_amount
tier_minimum_balance = balance_from_amount
tier_sequence_number ~ balance_from_amount | order of tiers within product / currency / term
updated_by_user = updated_by
deposit_account_id x | rate grid is per product; the account's contract rate is cbs.account.interest_rate

@account.standing_order = cbs.standing_order + cbs.account + cbs.deposit_product
aml_screening_status x
aml_screening_timestamp x
approval_required_flag x
approval_timestamp x
branch_code = account.branch_code
business_day_adjustment x
cancellation_reason_code x
cancellation_timestamp ~ updated_at | when order_status = CANCELLED
charge_bearer x
customer_notification_flag x
execution_count ~ pay.payment_order.standing_order_no | number of payment orders created by the standing order
frequency_code = frequency | (map)
instruction_reference = standing_order_no
instruction_status = order_status | (map)
notification_channel x
payment_reference = payment_purpose
priority_code x
product_code = deposit_product.product_code
setup_timestamp = created_at
transfer_amount = amount

@account.direct_debit_mandate = cbs.direct_debit_mandate
aml_review_date x
aml_review_required_flag x
aml_risk_score x
authorization_date = signed_on
authorization_method = authorisation_method | (map)
authorization_timestamp = signed_on | cast to timestamp
authorized_amount = max_amount
collection_count ~ pay.payment_order.amount | collections executed under the mandate
creditor_identifier = creditor_voen
dispute_flag x
effective_date = valid_from
expiry_date = valid_to
first_collection_date ~ pay.payment_order.value_date | first collection under the mandate
frequency_code = frequency | (map)
mandate_reference_number = mandate_ref
notification_preference x
originator_name = creditor_name
pre_notification_days x
regulatory_reporting_flag x
return_count ~ pay.payment_return.amount | returned collections
revocation_channel x
revocation_date = revoked_on
revocation_reason_code = revocation_reason
sec_code x | US ACH SEC code not applicable
signature_document_reference x
signature_on_file_flag ~ authorisation_method | = WET_SIGNATURE
loan_account_id ~ creditor_reference | when the creditor is the bank's own loan system

########## CHANNEL ##########
@channel.channel = chn.channel
aml_monitoring_enabled x
api_endpoint_url x
authentication_method x
channel_description = description
channel_status = channel_status | (map)
channel_type = channel_type | (map)
customer_segment_restriction x
effective_date = launched_on
encryption_standard x
geographic_scope x
kyc_capability ~ supports_account_opening | full when account opening is supported
last_modified_by = updated_by
omnichannel_orchestration_enabled x
operating_hours_description ~ is_24x7 | 24x7 or business hours
product_offering_scope x
region_code x
regulatory_reporting_flag x
sla_response_time_seconds x
sla_uptime_percentage x
subtype x
supports_investment_services x
supports_transactions = supports_payments
termination_date = retired_on
third_party_provider x
time_zone ~ | Asia/Baku (constant)
transaction_limit_daily x
transaction_limit_per_transaction x

@channel.branch = chn.branch
address_line_1 = address_line
address_line_2 x
atm_count ~ chn.atm.atm_id | ATMs with branch_id
branch_name = branch_name_en | fallback branch_name_az
branch_status = branch_status | (map)
branch_type = branch_type | (map)
bsa_aml_designation x | US BSA designation not applicable
closure_date = closed_on
drive_through_lanes x
email_address = email
fax_number x
fdic_certificate_number = cbar_branch_code | CBAR registration code replaces the FDIC certificate - see overrides
lease_expiration_date x
lease_or_owned x
market_code x
opening_date = opened_on
operating_hours_saturday = saturday_hours
operating_hours_sunday x
operating_hours_weekday = weekday_hours
parking_available x
performance_tier x
phone_number = phone
safe_deposit_box_count x | only has_safe_deposit flag captured
square_footage x
staff_capacity x
state_province ~ region_code | parent economic region / city name from mdm.admin_region
time_zone ~ | Asia/Baku (constant)
wheelchair_accessible = is_wheelchair_accessible
channel_id ~ | channel_code = BRANCH (constant)

@channel.atm = chn.atm
ada_compliant x
address_line_1 = address_line
address_line_2 x
average_daily_cash_dispensed ~ chn.atm_transaction.dispensed_amount | average per day
average_daily_transactions ~ chn.atm_transaction.atm_transaction_id | average count per day
biometric_authentication_enabled x
cash_cassette_configuration x
cash_cassette_count x
cash_replenishment_schedule x
check_imaging_enabled x
contactless_enabled = supports_contactless
daily_withdrawal_limit x
deposit_enabled = supports_cash_in
encryption_standard x
firmware_version x
installation_date = installed_on
ip_address x
last_cash_replenishment_date = last_replenished_at | cast to date
last_maintenance_date x
location_type = location_type | (map)
network_affiliations x
next_maintenance_date x
operational_status = operational_status | (map)
postal_code x
service_provider x
state_province ~ region_code | name from mdm.admin_region
supported_transaction_types x
surcharge_amount x
video_banking_enabled x
channel_id ~ | channel_code = ATM (constant)
currency_id ~ dispensed_currencies | first currency of the list

@channel.digital_channel = chn.digital_application
api_gateway_endpoint x
api_product_subscriptions x
authentication_method x
data_access_scope x
developer_contact_email x
developer_organization_name x
digital_channel_status = app_status | (map)
effective_from_date = released_on
effective_to_date = retired_on
eidas_certificate_reference x
encryption_standard x
environment ~ | production (constant)
feature_flags x
ip_whitelist x
is_baas_enabled x
last_activity_timestamp ~ chn.digital_session.started_at | latest session on the application
max_requests_per_minute x
oauth_client_identifier x
oauth_client_secret_hash x
onboarding_approval_status x
onboarding_approved_by x
onboarding_approved_date x
platform_variant = platform | (map)
rate_limit_tier x
risk_rating x
session_timeout_minutes x
sla_response_time_ms x
sla_uptime_percentage x
terms_accepted_date x
terms_of_service_version x
tpp_registration_number x
transaction_limit_daily x
transaction_limit_per_transaction x
version = app_version
webhook_url x

@channel.session = chn.digital_session + chn.digital_user + chn.digital_device + chn.digital_application
application_version = digital_application.app_version
authentication_level = auth_level | (map)
authentication_method = auth_method | (map)
browser_name x
browser_version x
device_fingerprint = digital_device.device_fingerprint
device_type = digital_device.device_type | (map)
duration_seconds ~ ended_at | ended_at - started_at
end_timestamp = ended_at
exit_page_url x
fraud_risk_score = chn.login_event.risk_score | login event of the session
geolocation_latitude x
geolocation_longitude x
landing_page_url x
language_preference = digital_user.preferred_language | lower-case
notes x
operating_system = digital_device.os_name
outcome ~ end_reason | (map)
page_view_count x
referrer_url x
session_status ~ end_reason | active when ended_at is null
session_type ~ | authenticated (constant: only authenticated sessions are recorded)
sla_actual_response_time_ms x
sla_compliance_flag x
sla_target_response_time_ms x
start_timestamp = started_at
termination_reason = end_reason | (map)
token = session_ref
transaction_count ~ pay.payment_order.session_ref | payment orders captured in the session
user_agent x

@channel.interaction = chn.interaction + chn.digital_session + chn.channel
api_endpoint x
api_payload_size_bytes x
api_response_code x
atm_authorization_code = chn.atm_transaction.authorisation_code | ATM interactions
atm_cash_dispensed_flag ~ chn.atm_transaction.dispensed_amount | > 0
atm_response_code = chn.atm_transaction.response_code | ATM interactions
atm_surcharge_amount = chn.atm_transaction.fee_amount | ATM interactions
contact_center_call_duration_seconds = duration_seconds | channel_type = CONTACT_CENTER
contact_center_interaction_mode = channel.channel_type | (map)
contact_center_ivr_path x
ctr_threshold_flag x
digital_device_type = chn.digital_device.device_type | via digital_session; (map)
digital_session_ip_address = digital_session.ip_address
digital_user_agent x
error_code x
error_message x
geolocation_latitude x
geolocation_longitude x
interaction_status = outcome | (map)
interaction_timestamp = started_at
interaction_type = interaction_type | (map)
product_service_code = product_type_code
resolution_status = outcome | (map)
sla_met_flag = sla_met
sla_target_seconds ~ sla_target_minutes | x 60
transaction_amount x

@channel.atm_transaction = chn.atm_transaction + chn.atm + pay.card_transaction
authorization_code = authorisation_code
card_entry_mode = entry_mode | (map)
cash_dispensed_amount = dispensed_amount
cash_dispensed_flag ~ dispensed_amount | > 0
dispute_flag ~ pay.card_transaction.transaction_status | = DISPUTED (via pay_card_transaction_ref)
fraud_flag x
fraud_score = pay.card_transaction.fraud_score | via pay_card_transaction_ref
interchange_fee_amount = pay.card_transaction.interchange_fee_amount | via pay_card_transaction_ref
network_code x
on_us_transaction_flag = is_on_us
pin_verified_flag x
posting_date = pay.card_transaction.clearing_date | via pay_card_transaction_ref
receipt_printed_flag x
response_description ~ response_code | description of the ISO 8583 response code
reversal_flag = is_reversal
settlement_amount = pay.card_transaction.billing_amount | via pay_card_transaction_ref
settlement_currency_code = pay.card_transaction.billing_currency_code | via pay_card_transaction_ref
settlement_date = pay.card_transaction.settlement_date | via pay_card_transaction_ref
surcharge_amount = fee_amount
terminal_location_code = atm.atm_code
terminal_type = atm.location_type | (map)
transaction_amount = requested_amount
transaction_reference_number = atm_transaction_ref
transaction_status = transaction_status | (map)
transaction_timestamp = transaction_at
transaction_type = transaction_type | (map)
original_transaction_atm_transaction_id ~ original_atm_transaction_ref | resolve by atm_transaction_ref

########## LOAN ##########
@loan.facility = los.facility + los.loan_account + los.credit_application + los.loan_product
agent_bank_flag x
all_in_rate ~ loan_account.effective_annual_rate | weighted over the facility's loans
amortization_type = loan_account.repayment_method | (map)
bank_hold_amount x
covenant_breach_flag ~ los.covenant.last_test_result | any BREACHED covenant
days_past_due ~ loan_account.days_past_due | max over the facility's loans
drawn_amount ~ loan_account.disbursed_amount | sum over the facility's loans
dscr x
facility_name ~ facility_type | facility_type + product name
facility_number = facility_no
facility_status = facility_status | (map)
first_drawdown_date ~ los.disbursement.value_date | earliest disbursement
ifrs9_stage ~ loan_account.ifrs9_stage | max over the facility's loans
interest_rate_basis = loan_account.rate_type | (map)
interest_rate_spread_bps = loan_account.spread_bps
loan_purpose_code = credit_application.loan_purpose
ltv_ratio ~ los.loan_collateral_link.ltv_at_origination | weighted
npl_flag ~ loan_account.loan_status | any NON_PERFORMING loan
origination_date = available_from
regulatory_segment ~ cbs.customer.customer_type | (map)
repayment_frequency = loan_account.repayment_frequency | (map)
syndicated_flag x
undrawn_amount ~ committed_amount | committed_amount - drawn amount

@loan.credit_application = los.credit_application + los.credit_decision + los.credit_bureau_inquiry + los.loan_product
annual_revenue = cbs.corporate_customer.annual_revenue_amount | business applicants
application_number = application_no
application_status = application_status | (map)
application_submitted_timestamp = submitted_at
application_type = application_type | (map)
approved_amount = credit_decision.approved_amount | final decision
approved_interest_rate = credit_decision.approved_rate | final decision
approved_term_months = credit_decision.approved_term_months | final decision
conditions_precedent = credit_decision.conditions_text | final decision
credit_committee_approval_date = credit_decision.decided_at | committee-level decision, cast to date
credit_score = credit_bureau_inquiry.credit_score | borrower's latest inquiry
decline_reason = credit_decision.decline_reason_code
dscr x
financial_statement_date x
kyc_completed ~ crm.kyc_record.kyc_status | current KYC = APPROVED
loan_purpose = loan_purpose | (map)
ltv_ratio ~ los.loan_collateral_link.ltv_at_origination | proposed collateral
pipeline_stage = application_status | (map)
regulatory_reporting_flag x
requested_currency = requested_currency_code
total_assets x
total_liabilities x
underwriting_decision = credit_decision.decision | final decision; (map)
kyc_record_id ~ crm.kyc_record.kyc_record_id | current KYC record of cif_no

@loan.loan_account = los.loan_account + los.delinquency_snapshot + los.loan_provision + los.write_off + los.loan_product + los.credit_application
account_number = loan_account_no
account_status = loan_status | (map)
accrued_fees x
accrued_interest = outstanding_interest
charge_off_amount = write_off.total_amount
charge_off_date = write_off.write_off_date
collateral_coverage_ratio ~ los.collateral.current_market_value | pledged value / outstanding principal
cure_date ~ los.loan_status_history.changed_at | transition from OVERDUE / NON_PERFORMING back to ACTIVE
current_interest_rate = interest_rate
day_count_convention = day_count_convention | (map)
delinquency_bucket = delinquency_snapshot.dpd_bucket | latest snapshot; (map)
ecl_provision_amount = loan_provision.provision_amount | latest IFRS9_ECL provision
forbearance_end_date ~ los.loan_modification.effective_date | forbearance effective_date + deferral_months
forbearance_flag ~ los.loan_modification.is_forbearance | any executed forbearance
forbearance_start_date = los.loan_modification.effective_date | is_forbearance = true
interest_rate_type = rate_type | (map)
next_payment_due_date ~ los.repayment_schedule.due_date | earliest open instalment
npl_classification = asset_classification | (map) STANDARD/WATCH->performing, SUBSTANDARD->substandard, DOUBTFUL->doubtful, LOSS->loss
npl_classification_date ~ los.loan_status_history.changed_at | entry into NON_PERFORMING
npl_trigger_event x
original_loan_amount = principal_amount
origination_date = contract_date
outstanding_principal_balance = outstanding_principal
payment_frequency = repayment_frequency | (map)
rate_reset_date ~ los.loan_rate_history.effective_from | next reset of a VARIABLE loan
rate_spread_bps = spread_bps
regulatory_classification_basis ~ | ifrs_9 + CBAR classification (constant) - see overrides
risk_weight_percent x
total_exposure ~ outstanding_principal | principal + interest + penalty
watch_list_date ~ los.delinquency_snapshot.snapshot_date | first snapshot with asset_classification = WATCH
watch_list_flag ~ asset_classification | = WATCH

@loan.amortization_schedule = los.repayment_schedule + los.loan_account
accrual_days ~ due_date | days since the previous due date
accrual_end_date = due_date
accrual_start_date ~ due_date | previous instalment's due date (or first disbursement)
actual_interest_amount = interest_paid
actual_payment_amount ~ principal_paid | principal + interest + fee + penalty paid
actual_payment_date = fully_paid_on
actual_principal_amount = principal_paid
amortization_type = loan_account.repayment_method | (map)
beginning_balance = opening_principal
day_count_convention = loan_account.day_count_convention | (map)
days_past_due ~ due_date | days overdue while not PAID
ending_balance = closing_principal
installment_number = installment_no
interest_rate = loan_account.interest_rate | rate valid at due_date (loan_rate_history)
is_final_payment ~ installment_no | last instalment of the current version
is_restructured ~ schedule_version | > 1
late_fee_amount = penalty_paid
payment_frequency = loan_account.repayment_frequency | (map)
payment_method x
payment_status = installment_status | (map)
prepayment_amount ~ los.repayment.principal_component | PARTIAL_PREPAYMENT allocations
restructure_date ~ los.loan_modification.effective_date | modification that created the schedule version
schedule_generation_date = created_at | cast to date
scheduled_fee_amount = fee_due
scheduled_interest_amount = interest_due
scheduled_principal_amount = principal_due
total_payment_amount = total_due
waived_amount x

@loan.drawdown = los.disbursement + los.loan_account + los.credit_application
approval_date x
available_commitment_amount ~ los.facility.committed_amount | committed - disbursed to date
benchmark_rate ~ los.loan_rate_history.benchmark_rate | rate row valid at value_date
beneficiary_account_number = destination_iban
commitment_utilization_pct ~ los.facility.committed_amount | disbursed / committed
disbursement_timestamp = executed_at
drawdown_date = value_date
drawdown_status = disbursement_status | (map)
drawdown_type ~ los.facility.facility_type | (map)
fee_currency = currency_code
funding_account_number x
gl_posting_date ~ cbs.account_transaction.booking_date | via cbs_transaction_ref
interest_period_days ~ value_date | days to the next due date
interest_rate = loan_account.interest_rate
interest_rate_type = loan_account.rate_type | (map)
maturity_date = loan_account.maturity_date
payment_method = disbursement_method | (map)
purpose = credit_application.purpose_description
reference_number = disbursement_ref
regulatory_reporting_flag x
repayment_type = loan_account.repayment_method | (map)
risk_weight_pct x
settlement_date = value_date
settlement_timestamp = executed_at
spread_bps = loan_account.spread_bps
swift_message_reference ~ pay.payment_message.message_ref | via payment_order_ref
syndication_flag x
trade_finance_reference x

@loan.repayment = los.repayment + los.loan_account + los.repayment_allocation
approval_timestamp x
approved_by x
days_past_due ~ value_date | DPD of the settled instalment at value_date
exchange_rate x
fee_amount = fee_component
interest_amount = interest_component
notes x
outstanding_balance_after_payment ~ loan_account.outstanding_principal | principal after allocation
payment_amount = amount
payment_date = value_date
payment_method = repayment_source | (map)
payment_processor_code x
payment_reference_number = repayment_ref
payment_status = repayment_status | (map)
payment_timeliness ~ value_date | compared with the instalment due_date
payment_type = repayment_type | (map)
penalty_interest_amount = penalty_component
posting_date = received_at | cast to date
prepayment_flag ~ repayment_type | PARTIAL_PREPAYMENT / FULL_PREPAYMENT
principal_amount = principal_component
reversal_date ~ updated_at | when repayment_status = REVERSED
reversal_flag ~ repayment_status | = REVERSED
scheduled_payment_date = los.repayment_schedule.due_date | via repayment_allocation
transaction_timestamp = received_at
waiver_amount x
waiver_reason x

@loan.covenant = los.covenant
amendment_count x
breach_consequence x
covenant_category = covenant_type | (map)
covenant_description = description
covenant_name ~ metric_code | name of the metric
created_by_user = created_by
cross_default_flag x
cure_mechanism x
cure_provision_flag x
data_classification x
effective_date x
expiration_date x
financial_statement_source x
grace_period_days x
last_amendment_date x
materiality_classification x
measurement_basis = metric_code
measurement_frequency = test_frequency | (map)
modified_by_user = updated_by
reference_number = covenant_ref
regulatory_framework x
regulatory_requirement_flag x
reporting_deadline_days x
responsible_party x
testing_level x
threshold_unit x
waiver_effective_date x
waiver_expiration_date x
waiver_granted_flag ~ covenant_status | = WAIVED

@loan.loan_ecl_provision = los.loan_provision + los.loan_account + los.delinquency_snapshot
accounting_framework = provision_basis | (map) IFRS9_ECL->IFRS 9, CBAR_REGULATORY->Local GAAP
approval_timestamp x
approved_by x
calculation_timestamp = calculated_at
collateral_coverage_ratio ~ los.collateral.current_market_value | pledged value / exposure
collateral_value ~ los.loan_collateral_link.pledged_amount | sum of pledged amounts
comments x
credit_impaired_indicator ~ ifrs9_stage | = 3
cumulative_provision_amount = provision_amount | stock of provision at reporting_date
days_past_due = delinquency_snapshot.days_past_due | snapshot at reporting_date
discount_rate x
ead = exposure_amount
ecl_model_code x
forbearance_indicator ~ los.loan_modification.is_forbearance | any executed forbearance
lgd x
model_version x
override_indicator ~ calculation_source | = MANUAL
override_reason x
pd x
previous_stage_classification ~ ifrs9_stage | stage of the previous reporting date
provision_currency = currency_code
provision_movement_amount = movement_amount_azn
provision_movement_type ~ movement_amount_azn | New / Increase / Decrease / Release from sign and history
provision_number ~ | loan_account_no + reporting_date + provision_basis
recovery_rate x
regulatory_reporting_indicator x
reporting_period_date = reporting_date
scenario_weight x
significant_increase_indicator ~ ifrs9_stage | = 2
stage_classification = ifrs9_stage | (map)
stage_migration_date ~ ifrs9_stage | first reporting date in the current stage
time_to_default_months x

@loan.modification = los.loan_modification + los.loan_account
approval_date = approved_on
approving_authority = approved_by
approving_authority_level x
cecl_stage_after ~ loan_account.ifrs9_stage | IFRS 9 stage after execution (replaces CECL) - see overrides
cecl_stage_before ~ los.loan_provision.ifrs9_stage | IFRS 9 stage before execution (replaces CECL) - see overrides
collateral_adjustment_flag x
covenant_waiver_flag x
created_by_user = created_by
execution_date = effective_date
fee_amount x
fee_currency x
forbearance_end_date ~ effective_date | effective_date + deferral_months
gain_loss_amount x
internal_notes = reason
is_regulatory_reportable x
is_tdr = is_forbearance | forbearance replaces US TDR - see overrides
legal_documentation_reference x
modification_date = effective_date
modification_number = modification_ref
modification_status = modification_status | (map)
modification_type = modification_type | (map)
modified_interest_rate = new_interest_rate
modified_maturity_date = new_maturity_date
modified_principal_amount = new_outstanding_principal
npl_status_after ~ los.loan_status_history.new_status | status after effective_date
npl_status_before ~ los.loan_status_history.previous_status | status before effective_date
original_interest_rate = old_interest_rate
original_maturity_date = old_maturity_date
original_principal_amount = old_outstanding_principal
payment_deferral_months = deferral_months
principal_forgiveness_amount ~ old_outstanding_principal | old - new principal for PRINCIPAL_REDUCTION
rationale = reason
request_date = requested_on
updated_by_user = updated_by

@loan.collateral_link = los.loan_collateral_link + los.collateral + los.collateral_valuation
allocation_percentage ~ pledged_amount | pledged_amount / collateral market value
collateral_coverage_ratio ~ pledged_amount | pledged value / loan outstanding
cross_collateralization_flag ~ collateral_id | collateral linked to more than one loan / facility
cross_default_flag x
current_value_as_of_date = collateral.last_valuation_date
eligible_collateral_value_amount ~ collateral.current_market_value | market value x (1 - haircut)
haircut_percentage = haircut_percent
insurance_expiration_date = collateral.insurance_expiry_date
insurance_policy_number = collateral.insurance_policy_no
insurance_required_flag ~ collateral.collateral_type | real estate and vehicles
last_revaluation_date = collateral.last_valuation_date
lender_loss_payee_flag x
lien_position = lien_rank | (map) 1->first, 2->second, 3->third
link_effective_date = linked_on
link_reference_number = pledge_contract_no
link_status = link_status | (map)
link_termination_date = released_on
ltv_ratio_at_origination = ltv_at_origination
margin_call_status x
margin_call_threshold_percentage x
next_revaluation_date = collateral_valuation.next_valuation_due | latest valuation
notes x
perfection_date = collateral.registered_on
perfection_jurisdiction ~ | AZE (constant)
perfection_method = collateral.registry_type | (map) state registry replaces UCC filing - see overrides
perfection_status ~ collateral.registered_on | perfected when registered_on is not null
pledged_value_amount = pledged_amount
pledged_value_currency = currency_code
revaluation_frequency x
substitution_allowed_flag x
ucc_expiration_date x | US UCC not applicable - see overrides
ucc_filing_number = collateral.registry_number | state pledge / mortgage registry number replaces the UCC filing - see overrides

@loan.write_off = los.write_off + los.loan_account + los.loan_provision
approval_authority x
approval_date x
call_report_schedule x | US call report not applicable
charge_off_reason_code = reason_code | (map)
charge_off_reason_description x
collateral_liquidation_flag x
collateral_liquidation_proceeds ~ los.repayment.amount | repayments with repayment_source = COLLATERAL_SALE
cumulative_recovery_to_date = recovered_to_date
debt_sale_date x
debt_sale_flag ~ reason_code | = DEBT_SALE
debt_sale_proceeds x
ead_at_default x
ecl_reserve_released_amount ~ loan_provision.provision_amount | provision released at write-off
fees_written_off_amount x
gl_posting_date x
guarantor_call_flag ~ los.guarantee.guarantee_status | = CALLED
guarantor_recovery_amount ~ los.repayment.amount | repayments with repayment_source = GUARANTEE_CALL
interest_written_off_amount = interest_amount
lgd_rate x
net_charge_off_amount ~ total_amount | total_amount - recovered_to_date
net_loss_after_recovery ~ total_amount | total_amount - recoveries - collateral proceeds
npl_classification_date ~ los.loan_status_history.changed_at | entry into NON_PERFORMING
principal_written_off_amount = principal_amount
recovery_pursuit_status = recovery_status | (map)
regulatory_classification_at_write_off = loan_account.asset_classification | (map)
regulatory_reporting_flag x
total_write_off_amount = total_amount
write_off_number = write_off_ref
write_off_status = write_off_status | (map)
write_off_type = write_off_type | (map)

@loan.credit_review = los.credit_review
collateral_revaluation_flag = collateral_revaluation_required
covenant_compliance_summary = covenant_compliance_summary | (map)
credit_committee_date = committee_date
credit_committee_decision = committee_decision | (map)
ecl_amount = los.loan_provision.provision_amount | IFRS9_ECL provision at review_date
financial_performance_assessment = financial_performance_assessment | (map)
npl_flag ~ new_asset_classification | SUBSTANDARD / DOUBTFUL / LOSS
previous_lgd x | LGD comes from the out-of-scope risk engine
previous_pd x | PD comes from the out-of-scope risk engine
recommended_action = recommended_action | (map)
regulatory_classification = new_asset_classification | (map)
rwa_amount x | RWA comes from the out-of-scope risk engine
stage_classification = new_ifrs9_stage | (map)

@loan.guarantee = los.guarantee + los.loan_account
amendment_count x
call_amount = called_amount
call_date = called_on
capital_relief_amount x
coverage_amount = guaranteed_amount
coverage_percentage = coverage_percent
cross_default_clause_flag x
data_classification x
documentation_type ~ guarantor_type | (map)
ecl_adjustment_amount x
effective_date = issued_on
enforceability_opinion_date x
enforceability_status x
guarantee_status = guarantee_status | (map)
guarantee_type ~ coverage_percent | full when 100 %, else partial
guarantor_type = guarantor_type | (map)
issue_date = issued_on
last_amendment_date x
legal_documentation_reference = contract_no
payment_received_amount ~ los.repayment.amount | repayments with repayment_source = GUARANTEE_CALL
payment_received_date ~ los.repayment.value_date | repayments with repayment_source = GUARANTEE_CALL
reference_number = guarantee_ref
regulatory_capital_relief_flag x
rwa_after_guarantee x
rwa_before_guarantee x
substitution_allowed_flag x

@loan.disbursement = los.disbursement + los.loan_account + los.credit_application + los.credit_decision
approval_authority_level x
approval_date x
comments x
conditions_precedent_checklist = credit_decision.conditions_text | final decision
conditions_precedent_satisfied_flag x
destination_account_name = destination_name
destination_bank_bic = destination_bank_code | SWIFT BIC or CBAR bank code
destination_bank_name ~ mdm.bank_directory.bank_name_en | by destination_bank_code
destination_routing_number = destination_bank_code | CBAR bank code replaces the ABA routing number - see overrides
disbursement_date = value_date
disbursement_method = disbursement_method | (map)
disbursement_status = disbursement_status | (map)
disbursement_timestamp = executed_at
exchange_rate x
exchange_rate_date x
fee_currency = currency_code
gl_account_code x
gl_posting_date ~ cbs.account_transaction.booking_date | via cbs_transaction_ref
net_disbursement_amount ~ amount | amount - fee_amount
partial_disbursement_flag ~ sequence_no | more than one disbursement or amount < principal
purpose = credit_application.purpose_description
reference_number = disbursement_ref
regulatory_reporting_category x
regulatory_reporting_flag x
reversal_date ~ updated_at | when disbursement_status = REVERSED
reversal_flag ~ disbursement_status | = REVERSED
sequence_number = sequence_no
settlement_date = value_date
swift_message_reference ~ pay.payment_message.message_ref | via payment_order_ref

@loan.pricing = los.loan_rate_history + los.loan_account + los.loan_product
all_in_rate = interest_rate
approval_authority x
approval_date x
base_rate = benchmark_rate
benchmark_rate_code = loan_account.benchmark_code
cap_rate = loan_product.max_rate | product cap
comments x
compounding_frequency x
day_count_convention = loan_account.day_count_convention | (map)
default_rate = loan_account.penalty_rate
default_spread_bps x
effective_date = effective_from
exception_flag x
exception_reason x
expiration_date = effective_to
floor_rate = loan_product.min_rate | product floor
ftp_rate x
lgd_at_pricing x
margin_rate ~ spread_bps | spread_bps / 100
model_code x
next_repricing_date ~ effective_to | next reset of a VARIABLE loan
pd_at_pricing x
prepayment_penalty_rate x
pricing_status ~ effective_to | active when effective_to is null
pricing_tier x
raroc_at_pricing x
rate_lock_expiration_date x
rate_lock_flag x
rate_type = loan_account.rate_type | (map)
reference_number ~ | loan_account_no + effective_from
regulatory_reporting_flag x
relationship_discount_bps x
repricing_frequency x
risk_rating_at_pricing ~ los.credit_decision.internal_rating | rating of the approving decision

@loan.lc = OUT_OF_SCOPE | trade finance (letters of credit) is out of the core retail scope
@loan.lc_drawing = OUT_OF_SCOPE | trade finance (LC drawings / amendments) is out of the core retail scope
@loan.documentary_collection = OUT_OF_SCOPE | trade finance (documentary collections) is out of the core retail scope
@loan.bank_guarantee = OUT_OF_SCOPE | trade finance (issued bank guarantees) is out of the core retail scope
@loan.trade_document = OUT_OF_SCOPE | trade finance (trade documents) is out of the core retail scope

########## PAYMENT ##########
@payment.instruction = pay.payment_order + pay.payment_message + pay.payment_rail + pay.fx_conversion + pay.clearing_record
aml_screening_status = screening_status | (map)
approval_timestamp = approved_at
clearing_system_reference = payment_message.clearing_reference
fx_rate = fx_conversion.deal_rate
instruction_status = payment_status | (map)
instruction_timestamp = created_at
intermediary_bank_bic ~ pay.correspondent_account.counterparty_swift_bic | correspondent chosen by routing
net_settlement_amount ~ amount | amount - fee_amount (OUR / SHA)
payment_amount = amount
payment_priority = priority | (map)
payment_rail_type = payment_rail.rail_code
reference_number = payment_order_ref
regulatory_reporting_flag = is_fms_reportable | Financial Monitoring Service reporting
rejection_reason_code = clearing_record.rejection_code
rejection_reason_description = status_reason | when payment_status = REJECTED
remittance_information = payment_purpose
sanctions_screening_status = screening_status | (map)
settlement_date = settled_at | cast to date
settlement_method = payment_rail.settlement_model | (map)
swift_message_type = payment_message.message_type | SWIFT_MT messages
swift_uetr = uetr

@payment.payment_transaction = pay.payment_order + pay.clearing_record + pay.clearing_batch + pay.payment_message + pay.fx_conversion + pay.payment_return
aml_screening_status = screening_status | (map)
clearing_house_reference = payment_message.clearing_reference
correspondent_bank_bic ~ pay.correspondent_account.counterparty_swift_bic | correspondent chosen by routing
cross_border_flag ~ creditor_country_code | <> AZE
exchange_rate = fx_conversion.deal_rate
execution_timestamp = sent_at
failure_reason_code = clearing_record.rejection_code
fee_currency = fee_currency_code
intermediary_bank_bic ~ pay.correspondent_account.counterparty_swift_bic | correspondent chosen by routing
net_settlement_position = clearing_batch.net_position_amount
payment_method = payment_type | (map)
payment_type = direction | (map) OUTGOING->Debit, INCOMING->Credit; returns from pay.payment_return
reference_number = payment_order_ref
regulatory_reporting_flag = is_fms_reportable
remittance_information = payment_purpose
return_reason_code = payment_return.return_reason_code
routing_priority = priority | (map)
sanctions_screening_status = screening_status | (map)
settlement_amount = amount | in settlement currency; FX legs from fx_conversion.buy_amount
settlement_currency = currency_code
settlement_cycle ~ payment_rail_id | from the rail's settlement model
settlement_date = clearing_record.settlement_date
settlement_status = clearing_record.clearing_status | (map)
settlement_timestamp = settled_at
swift_message_type = payment_message.message_type | SWIFT_MT messages
swift_uetr = uetr
transaction_status = payment_status | (map)

@payment.status_event = pay.payment_status_event + pay.payment_order
audit_trail_reference = payment_status_event_id
correspondent_bank_bic x
event_source_module = source_module
event_timestamp = changed_at
exception_severity x
exception_type = exception_type | (map)
max_retry_limit x
new_status_code = new_status | (map)
originating_system ~ | PAY (constant)
payment_amount = payment_order.amount
payment_channel = payment_order.channel_code
payment_direction = payment_order.direction | (map)
prior_status_code = previous_status | (map)
reason_code x
reason_description = change_reason
resolution_action x
resolution_timestamp ~ changed_at | when event_type = RESOLUTION
retry_count ~ event_type | number of RETRY events for the order
sanctions_screening_result = payment_order.screening_status | (map)
settlement_date = payment_order.value_date
sla_actual_minutes x
sla_breach_flag x
sla_target_minutes x
transaction_reference = payment_order.payment_order_ref

@payment.return = pay.payment_return + pay.payment_order + pay.payment_rail + pay.payment_message
addenda_information x
beneficiary_account_number = payment_order.creditor_iban | original payment order
clearing_house_name = payment_rail.rail_name
clearing_house_reference = payment_message.clearing_reference
contested_return_flag x
dishonored_return_flag x
fee_currency_code = currency_code
fraud_indicator_flag x
notification_date x
notification_sent_flag x
original_payment_date = payment_order.value_date
original_payment_reference = payment_order.payment_order_ref
originator_account_number = payment_order.debtor_iban
reason_code = return_reason_code
reason_description = reason_text
reconciliation_status ~ pay.reconciliation_item.match_status | item with internal_ref = return_ref
reference_number = return_ref
regulatory_reporting_flag x
resubmission_count x
resubmission_eligible_flag x
return_date = initiated_at | cast to date
return_status = return_status | (map)
return_timestamp = initiated_at
return_type ~ payment_rail.rail_code | (map) per rail
settlement_date = completed_at | cast to date
swift_message_type = payment_message.message_type | return message (pacs.004 / MT103 return)
window_days = payment_rail.return_window_days
instruction_id ~ original_payment_order_id | original payment order
payment_transaction_id ~ original_payment_order_id | original payment order

@payment.clearing_record = pay.clearing_record + pay.clearing_batch + pay.payment_order + pay.payment_message + pay.payment_rail
aml_screening_status = payment_order.screening_status | (map)
clearing_confirmation_timestamp = clearing_batch.settled_at
clearing_cycle_identifier = clearing_batch.cycle_no
clearing_fee_amount x
clearing_message_type = payment_message.message_type
clearing_participant_identifier = participant_bank_code
clearing_reference_number = clearing_ref
clearing_status = clearing_status | (map)
clearing_submission_timestamp = clearing_batch.submitted_at
collateral_requirement_amount x
counterparty_participant_identifier = counterparty_bank_code
cross_border_indicator ~ payment_order.creditor_country_code | <> AZE
foreign_exchange_rate x
funding_account_number ~ pay.correspondent_account.account_number | bank's CBAR settlement account
gross_clearing_amount = amount
liquidity_reserve_requirement_amount x
multilateral_netting_position ~ clearing_batch.net_position_amount | sign -> net_payer / net_receiver / neutral
net_settlement_obligation_amount = clearing_batch.net_position_amount
netting_group_identifier = clearing_batch.batch_ref
nostro_vostro_indicator ~ payment_order.direction | (map)
payment_instruction_count = clearing_batch.item_count
priority_indicator = payment_order.priority | (map)
regulatory_reporting_flag x
rejection_reason_code = rejection_code
rejection_reason_description = rejection_code | description from lkp_return_reason
sanctions_screening_status = payment_order.screening_status | (map)
settlement_confirmation_reference x
settlement_method = payment_rail.settlement_model | (map)
settlement_risk_exposure_amount x
settlement_status = clearing_status | (map)
settlement_timestamp = clearing_batch.settled_at
settlement_window_identifier = clearing_batch.cycle_no
source_system_identifier ~ | PAY (constant)

@payment.routing = pay.routing_rule + pay.payment_rail + pay.correspondent_account
aml_monitoring_level x
approval_threshold_amount x
approval_timestamp x
cost_basis_points x
cutoff_time_local = payment_rail.cutoff_time
cutoff_timezone ~ | Asia/Baku (constant)
daily_aggregate_limit_amount = correspondent_account.daily_limit_amount
effective_from_date = valid_from
effective_to_date = valid_to
engine_version x
intermediary_bank_name = correspondent_account.counterparty_name
liquidity_reserve_requirement_flag x
notes x
payment_rail_code = payment_rail.rail_code
rail_settlement_model = payment_rail.settlement_model | (map)
rule_status = rule_status | (map)
sanctions_screening_required_flag x
settlement_cycle_code ~ payment_rail.settlement_model | (map)
single_transaction_limit_amount = max_amount
sla_target_completion_minutes x
speed_minutes x
swift_message_type ~ payment_rail.message_standard | (map)
velocity_limit_count x
velocity_window_minutes x
vostro_account_number = correspondent_account.account_number | relationship_type = VOSTRO

@payment.beneficiary = pay.beneficiary
address_line1 = address_line
address_line2 x
approval_timestamp = verified_at
approved_by x
bank_address_line1 ~ mdm.bank_directory.address_line | by bank_code / swift_bic
bank_address_line2 x
bank_branch_name x
bank_city ~ mdm.bank_directory.city | by bank_code / swift_bic
bank_postal_code x
bank_state_province x
beneficiary_status = beneficiary_status | (map)
beneficiary_type = beneficiary_type | (map)
email_address x
intermediary_bank_bic x
intermediary_bank_name x
intermediary_bank_required x
last_payment_date = last_used_at | cast to date
legal_name = beneficiary_name
pep_status x
phone_number x
postal_code x
registration_date = created_at | cast to date
routing_code = bank_code | CBAR bank code; SWIFT BIC for foreign banks
routing_code_type ~ bank_code | CBAR_BANK_CODE or BIC
state_province x
tax_identification_number = tax_id
verification_date = verified_at | cast to date
verification_status ~ beneficiary_status | (map)

@payment.payment_mandate = cbs.direct_debit_mandate
amendment_date x
amendment_indicator x
aml_screening_status x
authorization_method = authorisation_method | (map)
authorization_reference = mandate_ref
cancellation_date = revoked_on
cancellation_reason = revocation_reason
collection_frequency = frequency | (map)
creditor_identifier = creditor_voen
dispute_flag x
end_date = valid_to
mandate_status = mandate_status | (map)
mandate_type = mandate_type | (map)
maximum_amount = max_amount
next_scheduled_collection_date x
reference_number = mandate_ref
regulatory_reporting_flag x
sanctions_screening_status x
sequence_type ~ mandate_type | (map) RECURRING->RECURRING, ONE_OFF->ONEOFF
signature_date = signed_on
start_date = valid_from

@payment.card_transaction = pay.card_transaction + pay.card + pay.card_product + pay.merchant
acquirer_bic = acquirer_id
authorization_code = authorisation_code
authorization_timestamp = transaction_at
avs_result_code x
billing_currency = billing_currency_code
card_present_flag = is_card_present
card_type = card_product.card_type | (map)
cardholder_present_flag ~ is_card_present | card-present implies cardholder-present
channel_type ~ pos_entry_mode | (map) with is_ecommerce / atm_code
cvv_result_code x
decline_reason_code = decline_reason
fraud_flag x
issuer_bic ~ | bank's own BIC when role = ISSUER (constant)
masked_pan = card.masked_pan
merchant_category_code = mcc
merchant_city = merchant.city | acquired merchants; otherwise parsed from merchant_name_location
network_reference_number x
pos_entry_mode = pos_entry_mode | (map)
posting_date = clearing_date
retrieval_reference_number = rrn
three_d_secure_flag ~ three_ds_result | AUTHENTICATED / ATTEMPTED
transaction_reference_number = card_transaction_ref
transaction_status = transaction_status | (map)
transaction_timestamp = transaction_at
transaction_type = transaction_type | (map)

@payment.sanction_screening = pay.sanction_screening_result + pay.payment_order
analyst_decision = decision | (map)
analyst_notes x
analyst_review_required_flag ~ match_status | = POTENTIAL_MATCH
analyst_review_timestamp = decided_at
auto_decision_flag ~ decided_by | decided without an analyst
false_positive_reason = false_positive_reason | (map)
match_status = match_status | (map)
match_type x
matched_entity_name = matched_entry_name
matched_field x
matched_party_role = screened_party_role | (map)
ofac_blocking_report_reference x | US OFAC blocking report not applicable
ofac_blocking_required_flag x | US OFAC blocking not applicable
regulatory_reporting_required_flag = payment_order.is_fms_reportable
retry_count x
risk_rating x
sar_filing_date x
sar_filing_reference x
screening_decision = decision | (map)
screening_duration_ms x
screening_error_code x
screening_error_message x
screening_reference_number = screening_ref
screening_system_name x
screening_timestamp = screened_at
watchlist_type = screening_list | (map) incl. AZ_DOMESTIC (Financial Monitoring Service list)
watchlist_version = list_version

@payment.fx_transaction = pay.fx_conversion
aml_screening_status x
base_currency_amount = sell_amount
base_currency_settlement_account = sell_account_no
booking_entity ~ | the bank (constant)
buy_sell_indicator ~ sell_currency_code | bank buys the customer's sell currency
counterparty_bic x
currency_pair ~ sell_currency_code | sell_currency_code || buy_currency_code
deal_reference_number = deal_ref
deal_timestamp = trade_at
fixing_date x
fixing_rate = cbar_rate | CBAR official rate of the day
forward_points x
purpose_code x
quote_currency_amount = buy_amount
quote_currency_settlement_account = buy_account_no
regulatory_reporting_flag x
sanctions_screening_status x
settlement_amount = buy_amount
settlement_date = value_date
settlement_method x
spot_rate_reference = rate_type
swift_message_type x
swift_uetr x
trade_date = trade_at | cast to date
transaction_status = deal_status | (map)
transaction_type ~ | spot (constant; only retail spot conversions)

@payment.correspondent_bank = pay.correspondent_account + mdm.bank_directory + pay.payment_rail
aml_risk_rating ~ mdm.country.aml_risk_level | country of the correspondent
contact_email x
contact_name x
contact_phone x
correspondent_city = bank_directory.city
correspondent_name = counterparty_name
credit_limit_amount x
cutoff_time_utc = cutoff_time | Asia/Baku -> UTC
daily_transaction_limit = daily_limit_amount
fee_structure_code x
gpi_enabled x
intermediary_bank_required x
kyc_next_review_date x
kyc_review_date x
kyc_status x
nostro_account_iban = account_number | relationship_type = NOSTRO
nostro_account_number = account_number | relationship_type = NOSTRO
payment_rail_types = payment_rail.rail_code
preferred_intermediary_bic x
primary_currency = currency_code
regulatory_approval_reference x
regulatory_approval_required x
relationship_end_date = closed_on
relationship_start_date = opened_on
relationship_status = account_status | (map)
relationship_type = relationship_type | (map)
service_level_agreement_reference x
settlement_cycle x
settlement_method = payment_rail.settlement_model | (map)
supported_currencies = currency_code | one currency per account
swift_message_types x
vostro_account_number = account_number | relationship_type = VOSTRO

@payment.payment_channel = pay.payment_rail
aml_screening_required x
batch_processing_supported ~ settlement_model | = DEFERRED_NET
channel_code = rail_code
channel_name = rail_name
channel_status = rail_status | (map)
channel_type ~ settlement_model | (map) RTGS/INSTANT->real_time, DEFERRED_NET->batch
charge_bearer_default x
clearing_house_identifier = operator_name
cross_border_enabled ~ rail_code | = SWIFT
daily_transaction_limit x
effective_from_date x
effective_to_date x
fee_structure_code x
gpi_enabled x
intermediary_bank_allowed x
maximum_transaction_amount = max_amount
minimum_transaction_amount = min_amount
network_operator = operator_name
nostro_account_required x
operating_timezone ~ | Asia/Baku (constant)
priority_levels_supported x
regulatory_reporting_required x
sanctions_screening_required x
settlement_cycle ~ settlement_model | (map)
settlement_model = settlement_model | (map)
sla_target_completion_minutes x
standard_fee_amount x
swift_message_types ~ message_standard | (map)
vostro_account_required x

@payment.reconciliation = pay.reconciliation_run + pay.payment_rail
audit_trail_reference = run_ref
break_item_count = unmatched_items
card_network_name ~ reconciliation_type | scheme of CARD_SCHEME reconciliations
clearing_house_identifier = payment_rail.operator_name
exception_count ~ pay.reconciliation_item.match_status | items with EXCEPTION
external_statement_reference = external_statement_ref
matched_payment_count = matched_items
matching_rule_set x
notes x
payment_rail_type = payment_rail.rail_code
reconciliation_date = business_date
reconciliation_method x
reconciliation_status = run_status | (map)
reconciliation_timestamp = completed_at
reference_number = run_ref
regulatory_reporting_flag x
resolution_status ~ pay.reconciliation_item.match_status | resolved when no open exceptions
resolution_timestamp ~ pay.reconciliation_item.resolved_at | last resolution
settlement_date = business_date
sla_actual_hours x
sla_breach_flag x
sla_target_hours x
tolerance_threshold_amount x
total_payment_count = total_items
total_reconciled_amount = matched_amount
unmatched_payment_count = unmatched_items
value_date = business_date

@payment.card = pay.card + pay.card_product
activation_date = activated_at | cast to date
atm_withdrawal_enabled_flag = atm_enabled
bin_number = card_product.bin
brand = card_product.card_scheme | (map)
cancellation_date = closed_on
card_number = masked_pan | masked PAN only (PCI DSS) - see overrides
card_status = card_status | (map)
card_type = card_product.card_type | (map)
cardholder_name = embossed_name
chip_enabled_flag ~ is_virtual | physical cards are chip cards
contactless_enabled_flag = is_contactless
currency_code = card_product.currency_code
cvv_hash x | CVV is never stored (PCI DSS) - see overrides
daily_transaction_limit = daily_purchase_limit
daily_withdrawal_limit = daily_cash_limit
delivery_address x
design_code x
embossing_name = embossed_name
fraud_alert_flag ~ card_status | = BLOCKED_FRAUD
international_usage_enabled_flag = international_enabled
issue_date = issued_on
last_transaction_date ~ pay.card_transaction.transaction_at | latest transaction
online_transaction_enabled_flag = ecommerce_enabled
pin_set_flag x
pos_transaction_enabled_flag x
product_code = card_product.card_product_code
reissue_reason_code = status_reason | when the card replaced another card
token_provisioned_flag = is_wallet_tokenised
payment_channel_id ~ | CARD_SCHEME rail (constant)

@payment.merchant = pay.merchant + cbs.corporate_customer
activation_date = onboarded_on
aml_screening_date x
aml_screening_status x
annual_transaction_volume ~ pay.card_transaction.transaction_amount | sum over 12 months
average_transaction_amount ~ pay.card_transaction.transaction_amount | average
business_address_line1 = address_line
business_address_line2 x
business_city = city
business_postal_code x
business_state_province = region_code | name from mdm.admin_region
category_code = mcc
chargeback_threshold_percentage x
doing_business_as_name = trading_name
is_high_risk ~ risk_level | HIGH / VERY_HIGH
merchant_name = legal_name
merchant_status = merchant_status | (map)
merchant_type x
onboarding_date = onboarded_on
pci_attestation_date x
pci_compliance_level x
primary_contact_email = cbs.customer_contact.contact_value | primary EMAIL contact of the merchant's cif_no
primary_contact_name x
primary_contact_phone = cbs.customer_contact.contact_value | primary MOBILE / LANDLINE contact of the merchant's cif_no
registration_number = corporate_customer.state_registration_no
risk_rating = risk_level | (map)
settlement_cycle_days x
supports_cross_border_payments x
supports_recurring_payments x
tax_identification_number = voen
termination_date = terminated_on
website_url = cbs.customer_contact.contact_value | WEBSITE contact of the merchant's cif_no
industry_code_id ~ mcc | resolve mdm.industry_code (classification_system = MCC, code_value = mcc)

@payment.reconciliation_item = pay.reconciliation_item
exception_flag ~ match_status | = EXCEPTION
match_status = match_status | (map)
matched_amount = amount | when match_status = MATCHED
reconciliation_sequence ~ reconciliation_item_id | order within the run
payment_transaction_id ~ internal_ref | resolve payment order by payment_order_ref

########## REFERENCE ##########
@reference.currency = mdm.currency + mdm.exchange_rate
benchmark_rate_type x
central_bank_name x
currency_name = currency_name_en
currency_status = currency_status | (map)
currency_type ~ is_precious_metal | commodity for precious metals, else fiat
effective_from_date = effective_from
effective_to_date = effective_to
is_convertible x
is_crypto_currency x
is_fund_currency x
is_legal_tender ~ is_base_currency | AZN
is_restricted x
iso_code = currency_code
issuing_country_code ~ mdm.country.iso_alpha3 | country whose currency_code is this currency
last_revaluation_date ~ exchange_rate.rate_date | latest CBAR_OFFICIAL rate date
notes x
priority_rank x
rounding_method x
settlement_lag_days x

@reference.country = mdm.country
ach_system_name x
active_flag = is_active
aml_risk_rating = aml_risk_level | (map)
basel_committee_member_flag x
business_day_convention x
capital_city x
country_name = country_name_en
crs_jurisdiction_flag x
crs_reportable_jurisdiction_flag x
eea_member_flag x
effective_from_date x
effective_to_date x
fatca_giin_required_flag x | US FATCA not applicable
fatca_jurisdiction_flag x | US FATCA not applicable
fatf_high_risk_flag = fatf_blacklist_flag
fatf_member_flag x
iban_required_flag = is_iban_country
intermediate_region x
iso_alpha_2_code = iso_alpha2
iso_alpha_3_code = iso_alpha3
iso_numeric_code = iso_numeric
oecd_member_flag x
ofac_sanctions_flag = is_sanctioned_jurisdiction | UN / domestic / EU / OFAC sanctioned jurisdiction
ofac_sanctions_program x
official_name = official_name_en
risk_rating = aml_risk_level | (map)
rtgs_system_name x
settlement_cycle x
sovereign_credit_rating x
sovereign_rating_agency x
sovereign_rating_date x
sovereign_status x
tax_haven_flag = is_offshore_zone

@reference.rate_benchmark = mdm.rate_benchmark
alternative_benchmark_names x
benchmark_family x
benchmark_status = benchmark_status | (map)
benchmark_type = benchmark_type | (map)
business_day_convention x
calculation_methodology x
compounding_convention x
data_source_description = publication_source
day_count_convention = day_count_convention | (map)
discontinuation_date = discontinued_on
effective_date = effective_from
fallback_spread_adjustment x
ibor_transition_status x
is_risk_free_rate ~ benchmark_type | = RISK_FREE
is_secured_rate x
last_publication_date ~ mdm.benchmark_rate_fixing.fixing_date | latest fixing
lookback_period_days x
notes x
observation_shift_days x
panel_bank_count x
payment_delay_days x
publication_time x
regulatory_recognition_status x
regulatory_regime x
regulatory_reporting_code x
tenor_convention = tenor
transaction_volume_threshold x
usage_scope x

@reference.benchmark_rate_fixing = mdm.benchmark_rate_fixing + mdm.rate_benchmark
audit_trail_reference = decision_reference
business_day_convention x
compounding_method x
day_count_convention = rate_benchmark.day_count_convention | (map)
effective_date = fixing_date
fallback_methodology x
fallback_rate_indicator x
is_business_day ~ fixing_date | from the holiday calendar
is_revised ~ revision_no | > 0
number_of_transactions x
observation_period_end x
observation_period_start x
publication_timestamp = published_at
rate_basis_points ~ rate_percent | x 100
rate_status = fixing_status | (map)
rate_value = rate_percent
reconciliation_status x
regulatory_reporting_flag x
revision_reason x
revision_sequence = revision_no
source_authority = rate_benchmark.administrator_name
spread_adjustment x
superseded_rate_value ~ rate_percent | value of the previous revision
tenor_code = rate_benchmark.tenor
volume_traded x

@reference.exchange_rate = mdm.exchange_rate
benchmark_rate_flag ~ rate_type | = CBAR_OFFICIAL
comments x
cross_rate_flag x
ecb_published_flag x
effective_timestamp = valid_from
expiry_timestamp = valid_to
fed_published_flag x
gl_revaluation_eligible_flag ~ rate_type | = CBAR_OFFICIAL
holiday_adjusted_flag x
inverse_rate_value ~ rate | nominal / rate
publication_timestamp = published_at
rate_status = rate_status | (map)
rate_type = rate_type | (map)
rate_value = rate | rate / nominal
regulatory_reporting_eligible_flag ~ rate_type | = CBAR_OFFICIAL
settlement_date = rate_date
source_provider = rate_source
spread_bps ~ rate | difference to the CBAR official rate of the day
tenor ~ | SPOT (constant)
trading_session x
triangulation_method x
volatility_indicator x

@reference.holiday_calendar = mdm.holiday_calendar
applies_to_derivatives x
applies_to_securities x
business_day_convention x
calendar_status = calendar_status | (map)
calendar_type x
calendar_url x
calendar_version = row_version
effective_from_date x
effective_to_date x
financial_center_code x
governing_authority x
is_default_calendar = is_default
last_updated_date = updated_at | cast to date
notes x
publication_date x
regulatory_reporting_code x
settlement_cycle_days x
supports_partial_days ~ mdm.holiday_date.day_type | any PARTIAL_DAY
weekend_pattern = weekend_pattern | (map)

@reference.holiday_date = mdm.holiday_date + mdm.holiday_calendar
actual_holiday_date = calendar_date
affects_accrual x
affects_payment = holiday_calendar.applies_to_payments
announcement_date x
business_day_convention x
effective_date = calendar_date
expiration_date x
holiday_date = calendar_date
holiday_name = holiday_name_en
holiday_type = day_type | (map)
is_active ~ is_deleted | not deleted
is_partial_day ~ day_type | = PARTIAL_DAY
last_modified_by = updated_by
market_identifier_code x
notes x
observance_rule = observance_rule | (map)
partial_day_close_time x
partial_day_open_time x
payment_system_code = holiday_calendar.calendar_code | AZIPS / XOHKS / IPS calendars
recurring_pattern x
region_code x
regulatory_reference = decree_reference
year ~ calendar_date | extract year

@reference.bic_directory = mdm.bank_directory + mdm.country
address_line_1 = address_line
address_line_2 x
bic11 ~ swift_bic | padded with XXX to 11 characters
bic8 ~ swift_bic | first 8 characters
bic_code = swift_bic
branch_name x
business_day_convention x
connectivity_status ~ is_swift_connected | live / inactive
correspondent_banking_role x
cut_off_time_local x
effective_date = valid_from
expiry_date = valid_to
iban_supported = country.is_iban_country
institution_name = bank_name_en
institution_type = institution_type | (map)
is_active ~ license_status | = ACTIVE
national_identifier_code = bank_code | CBAR bank code
payment_services_enabled ~ is_azips_participant | AZIPS / XOHKS / IPS participation
postal_code x
regulatory_status = license_status | (map)
routing_number = bank_code | CBAR bank code replaces the ABA routing number - see overrides
securities_services_enabled x
sepa_participant x
state_province x
swift_service_profile x
time_zone x
trade_finance_services_enabled x

@reference.lei_registry = cbs.corporate_customer + mdm.bank_directory
bic_code = mdm.bank_directory.swift_bic | LEIs of financial institutions
data_source ~ | LEIs captured on customers and banks (no GLEIF feed)
entity_category ~ legal_form | (map)
entity_expiration_date x
entity_expiration_reason x
entity_registration_number = state_registration_no
entity_status ~ cbs.customer.customer_status | (map)
headquarters_address_city x
headquarters_address_country_code x
headquarters_address_line_1 x
headquarters_address_line_2 x
headquarters_address_postal_code x
headquarters_address_region x
initial_registration_date x
last_update_date = updated_at | cast to date
legal_address_city = cbs.customer_address.city | address_type = LEGAL
legal_address_line_1 = cbs.customer_address.address_line_1 | address_type = LEGAL
legal_address_line_2 = cbs.customer_address.address_line_2 | address_type = LEGAL
legal_address_postal_code = cbs.customer_address.postal_code | address_type = LEGAL
legal_address_region = cbs.customer_address.region_code | address_type = LEGAL
legal_entity_name = legal_name
legal_entity_name_local = legal_name
legal_form_code = legal_form
legal_form_name = legal_form | name from lkp_legal_form
lei_code = lei_code | union with mdm.bank_directory.lei_code
lei_status x
managing_lou_code x
managing_lou_name x
next_renewal_date x
record_created_timestamp = created_at
record_updated_timestamp = updated_at
registration_authority_code x
registration_authority_name = registration_authority
relationship_last_update_date x
relationship_status x
successor_lei x
ultimate_parent_lei x
validation_source x
lei_registry_id ~ lei_code | surrogate key generated from lei_code

@reference.product_type = mdm.product_type
aml_monitoring_required_flag x
asset_class x
benchmark_rate_type x
booking_model = ifrs9_measurement | (map)
ccar_dfast_category x | US CCAR / DFAST not applicable
cecl_portfolio_segment x | US CECL not applicable - see overrides
collateral_required_flag = los.loan_product.collateral_required | loan products
credit_risk_flag ~ product_family | LOAN / CREDIT_LINE / OVERDRAFT / CARD (credit)
crs_reportable_flag x
effective_end_date = withdrawn_on
effective_start_date = launched_on
fatca_reportable_flag x | US FATCA not applicable
fee_schedule_type x
gl_account_mapping = cbs.deposit_product.gl_code | deposit products
interest_bearing_flag = is_interest_bearing
kyc_requirement_level = kyc_requirement_level | (map)
liquidity_risk_flag x
lob_ownership = owning_system
market_risk_flag x
maximum_amount = los.loan_product.max_amount | loan products
minimum_amount = los.loan_product.min_amount | loan products
multi_currency_flag ~ currency_scope | = MULTI_CURRENCY
operational_risk_flag x
product_family = product_family | (map)
product_lifecycle_status = product_status | (map)
product_type_description = product_name_en
product_type_name = product_name_en
regulatory_product_category_basel x
regulatory_product_category_ifrs9 = ifrs9_measurement | (map)
regulatory_reporting_category = cbar_reporting_category
rwa_approach x
sla_service_level x
sub_product_type x
tax_reporting_category x
typical_term_months x
updated_by_user = updated_by

@reference.jurisdiction = mdm.country
accounting_standard x
aml_authority x
basel_implementation_status x
bic_country_code = iso_alpha2
business_day_convention x
capital_adequacy_framework x
credit_loss_methodology x
crs_status x
data_privacy_regime x
effective_from_date x
effective_to_date x
fatca_status x | US FATCA not applicable
high_risk_jurisdiction_flag ~ fatf_blacklist_flag | FATF black or grey list
iban_supported_flag = is_iban_country
insolvency_regime_type x
jurisdiction_code = iso_alpha3
jurisdiction_level ~ | national (constant)
jurisdiction_name = country_name_en
jurisdiction_status ~ is_active | active / inactive
legal_system_type x
netting_enforceability_flag x
netting_opinion_date x
primary_regulator x
regulatory_framework x
rtgs_system_name x
sanctions_regime_flag = is_sanctioned_jurisdiction
securities_regulator x
short_name = country_name_en
sovereign_credit_rating x
sovereign_rating_agency x
sovereign_rating_date x
stress_testing_requirement x
tax_haven_classification ~ is_offshore_zone | tax haven / standard
tax_treaty_network_flag x

@reference.industry_code = mdm.industry_code
aml_risk_rating = aml_risk_level | (map)
classification_system = classification_system | (map)
climate_risk_exposure x
code_description = name_en
code_path ~ parent_industry_code_id | recursive path of parent codes
code_short_name x
concentration_risk_flag x
cyclical_sensitivity x
effective_date = effective_from
esg_risk_category x
expiration_date = effective_to
gics_equivalent_code x
icb_equivalent_code x
industry_code_status = code_status | (map)
industry_group_name x
last_review_date x
naics_equivalent_code x
parent_code_value ~ parent_industry_code_id | code_value of the parent row
regulatory_reporting_category x
risk_weight_category x
sanctions_exposure_flag x
sector_name ~ section_code | name of the NACE / IFNT section
sic_equivalent_code x
sub_industry_name x
superseded_by_code_value x
usage_notes x

########## QUALIFIED ADDITIONS (FK links resolved after review) ##########
# single regulatory jurisdiction: all bank-operated objects and customer relationships are under Azerbaijani jurisdiction
customer.kyc_record.jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
customer.kyc_review_event.jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
customer.risk_rating.jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
customer.onboarding_case.regulatory_jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
loan.facility.jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
loan.guarantee.jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
payment.payment_mandate.jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
payment.fx_transaction.regulatory_reporting_jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
channel.channel.jurisdiction_id ~ | AZE (constant)
channel.channel.country_id ~ | AZE (constant)
channel.channel.currency_id ~ | AZN (constant)
channel.channel.bic_directory_id ~ | bank's own BIC (constant)
channel.branch.country_id ~ | AZE (constant)
channel.branch.currency_id ~ | AZN (constant)
channel.branch.jurisdiction_id ~ | AZE (constant)
channel.branch.holiday_calendar_id ~ | AZ_BANKING calendar (constant)
channel.atm.country_id ~ | AZE (constant)
channel.atm.holiday_calendar_id ~ | AZ_BANKING calendar (constant)
channel.digital_channel.jurisdiction_id ~ | AZE (constant)
payment.card.issuing_country_id ~ | AZE - the bank is the issuer (constant)
reference.jurisdiction.holiday_calendar_id ~ | AZ_BANKING calendar for AZE, else none
# business-day calendars of AZN products
loan.loan_account.holiday_calendar_id ~ | AZ_BANKING calendar (constant)
loan.amortization_schedule.holiday_calendar_id ~ | AZ_BANKING calendar (constant)
loan.drawdown.holiday_calendar_id ~ | AZ_BANKING calendar (constant)
account.standing_order.holiday_calendar_id ~ | AZ_BANKING calendar (constant)
payment.payment_mandate.holiday_calendar_id ~ | AZ_BANKING calendar (constant)
# geography / industry of the borrower via cif_no
loan.facility.country_id ~ cbs.customer.residence_country_code | borrower's country via cif_no
loan.loan_account.country_id ~ cbs.customer.residence_country_code | borrower's country via cif_no
loan.drawdown.country_id ~ cbs.customer.residence_country_code | borrower's country via loan_account.cif_no
loan.credit_application.borrower_country_id ~ cbs.customer.residence_country_code | applicant's country via cif_no
loan.facility.industry_code_id ~ cbs.corporate_customer.industry_code | borrower's activity code via cif_no
loan.credit_application.industry_code_id ~ cbs.corporate_customer.industry_code | applicant's activity code via cif_no
loan.credit_review.industry_code_id ~ cbs.corporate_customer.industry_code | borrower's activity code via cif_no
loan.disbursement.destination_country_id ~ destination_iban | country from the IBAN prefix (alpha-2 -> alpha-3)
# loan event links
loan.loan_ecl_provision.credit_review_id ~ loan_account_id | latest APPROVED credit review of the loan on or before reporting_date
loan.modification.credit_review_id ~ loan_account_id | latest APPROVED credit review of the loan before the modification
loan.write_off.credit_review_id ~ loan_account_id | latest APPROVED credit review of the loan before write_off_date
loan.write_off.modification_id ~ loan_account_id | latest executed modification of the loan before write_off_date
loan.loan_account.payment_mandate_id ~ loan_account_no | cbs.direct_debit_mandate with creditor_reference = loan_account_no
loan.repayment.channel_id ~ repayment_source | (map) TERMINAL->PAYMENT_TERMINAL, TRANSFER/AUTO_DEBIT->channel of the payment order
# account / payment links
account.balance.statement_id ~ account_id | statement of the account whose period contains balance_date
account.direct_debit_mandate.authorization_channel_id ~ authorisation_method | (map) INTERNET_BANKING / MOBILE_APP -> channel_code
customer.party_relationship.relationship_limit_currency_id ~ los.guarantee.currency_code | guarantor relationships
payment.instruction.originating_digital_channel_id ~ session_ref | chn.digital_session.digital_application_id of the session
payment.instruction.product_type_id ~ payment_type | product_type_code of the payment service (PAYMENT_SERVICE family) per payment_type
payment.payment_transaction.product_type_id ~ payment_type | product_type_code of the payment service per payment_type
payment.clearing_record.product_type_id ~ payment_order.payment_type | product_type_code of the payment service per payment_type
payment.routing.product_type_id ~ payment_type | product_type_code of the payment service per payment_type
payment.fx_transaction.product_type_id ~ | FX conversion product (constant)
payment.fx_transaction.payment_transaction_id ~ pay.payment_order.fx_conversion_id | payment order referencing the deal
payment.payment_mandate.authorizing_account_holder_id ~ customer_id | cbs.account_holder of customer_id on account_id
payment.payment_channel.primary_currency_id ~ supported_currencies | first currency of the list
loan.guarantee.guarantee_guarantor_party_id ~ guarantor_cif_no | resolve the guarantor's party by cif_no (MVM carries two guarantor FKs)
loan.guarantee.guarantee_party_id ~ guarantor_cif_no | resolve the guarantor's party by cif_no (MVM glossary: Guarantor Identifier)
customer.individual_profile.cltv_calculation_date ~ | date of the lakehouse CLTV calculation
customer.party.preferred_currency_id x | preferred currency not captured
customer.party_contact.country_id ~ contact_value | country from the E.164 calling code
account.account_transaction.counterparty_party_id ~ counterparty_iban | counterparty party when the IBAN is an on-us account (cbs.account.customer_id)
account.statement.delivery_channel_id ~ delivery_channel | (map) INTERNET_BANKING -> channel_code
account.account_fee.waiver_channel_id x | waiver channel not captured
account.overdraft_facility.origination_channel_id ~ los.credit_application.channel_code | channel of the LOS application via los_facility_no
account.status_history.initiating_channel_id x | initiating channel not captured on status changes
account.holder.tax_residency_country_id ~ customer.tax_residence_country_code | holder's tax residence
account.standing_order.beneficiary_party_id ~ beneficiary_iban | beneficiary party when the IBAN is an on-us account
loan.credit_application.currency_id ~ requested_currency_code | requested currency
loan.repayment.source_account_deposit_account_id ~ source_account_no | debited CBS account
payment.instruction.instruction_beneficiary_account_deposit_account_id ~ creditor_account_no | creditor account when on-us (cbs.account by account_no / IBAN)
payment.instruction.regulatory_reporting_jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
payment.payment_transaction.regulatory_reporting_jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
payment.clearing_record.regulatory_reporting_jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
payment.sanction_screening.jurisdiction_id ~ | AZE - single regulatory jurisdiction of the bank (constant)
payment.payment_mandate.primary_payment_creditor_account_deposit_account_id x | creditor account not captured (creditor identified by VOEN / reference)
payment.merchant.settlement_currency_id ~ settlement_iban | AZN - settlement to an AZ IBAN
