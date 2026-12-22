-- mdm_db : secondary indexes
CREATE UNIQUE INDEX uq_bank_directory_bank_code ON core.bank_directory (bank_code) WHERE bank_code IS NOT NULL AND NOT is_deleted;
CREATE UNIQUE INDEX uq_bank_directory_bic       ON core.bank_directory (swift_bic) WHERE swift_bic IS NOT NULL AND NOT is_deleted;
CREATE INDEX ix_bank_directory_iban_bank_id     ON core.bank_directory (iban_bank_id);

CREATE INDEX ix_exchange_rate_lookup ON core.exchange_rate (currency_code, rate_type, rate_date DESC);
CREATE INDEX ix_holiday_date_date    ON core.holiday_date (calendar_date);
CREATE INDEX ix_benchmark_fixing_date ON core.benchmark_rate_fixing (fixing_date);
CREATE INDEX ix_industry_code_code   ON core.industry_code (code_value);

-- every FK gets a supporting index
CALL core.create_missing_fk_indexes('core');
