-- Run while connected to the maintenance database (postgres).
CREATE DATABASE crm_db WITH ENCODING 'UTF8' TEMPLATE template0;
COMMENT ON DATABASE crm_db IS 'Source system 2 - CRM / KYC Onboarding: prospects, onboarding cases, KYC / CDD records and reviews, identity documents, screening, customer risk rating, segmentation, consents, relationship-manager assignment.';
