-- pay_db : logical-replication publication for CDC (Debezium / Databricks Lakeflow Connect).
-- publish_via_partition_root = true -> card_transaction partitions are published as the parent table.
CREATE PUBLICATION pub_pay_cdc FOR TABLES IN SCHEMA core WITH (publish_via_partition_root = true);
COMMENT ON PUBLICATION pub_pay_cdc IS 'CDC feed of all core.* tables of pay_db for the lakehouse ingestion.';
