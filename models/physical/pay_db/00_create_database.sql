-- Run while connected to the maintenance database (postgres).
CREATE DATABASE pay_db WITH ENCODING 'UTF8' TEMPLATE template0;
COMMENT ON DATABASE pay_db IS 'Source system 4 - Payments & Cards hub: payment orders over AZIPS / XÖHKS / IPS / SWIFT / on-us, clearing, returns, screening, FX conversions, card issuing and card transactions, merchant acquiring, reconciliation.';
