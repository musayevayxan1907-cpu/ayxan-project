-- Run while connected to the maintenance database (postgres).
CREATE DATABASE cbs_db WITH ENCODING 'UTF8' TEMPLATE template0;
COMMENT ON DATABASE cbs_db IS 'Source system 3 - Core Banking System: customer information file (CIF, golden customer record) and deposit / current accounts, balances, postings, interest, fees, standing orders, direct debits, statements.';
