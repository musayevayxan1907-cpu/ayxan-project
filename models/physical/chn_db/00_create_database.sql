-- Run while connected to the maintenance database (postgres).
CREATE DATABASE chn_db WITH ENCODING 'UTF8' TEMPLATE template0;
COMMENT ON DATABASE chn_db IS 'Source system 6 - Digital & Branch Channels: channel catalogue, branches, staff, ATMs and ATM transactions, internet / mobile banking users, devices, sessions, logins, customer interactions (branch, contact centre, chat).';
