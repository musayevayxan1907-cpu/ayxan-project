-- Run while connected to the maintenance database (postgres).
CREATE DATABASE mdm_db WITH ENCODING 'UTF8' TEMPLATE template0;
COMMENT ON DATABASE mdm_db IS 'Source system 1 - Reference / Master Data Management (currencies, countries, regions, bank directory, CBAR rates, calendars, industry codes, product catalogue).';
