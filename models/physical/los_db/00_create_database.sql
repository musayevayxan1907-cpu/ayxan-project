-- Run while connected to the maintenance database (postgres).
CREATE DATABASE los_db WITH ENCODING 'UTF8' TEMPLATE template0;
COMMENT ON DATABASE los_db IS 'Source system 5 - Loan Origination & Servicing: credit applications, bureau inquiries, decisions, facilities, loan accounts, schedules, disbursements, repayments, collateral, guarantees, restructuring, delinquency, provisions, write-offs.';
