-- cbs_db : logical-replication publication for CDC (Debezium / Databricks Lakeflow Connect).
-- publish_via_partition_root = true -> changes of account_transaction partitions are published as the parent table.
CREATE PUBLICATION pub_cbs_cdc FOR TABLES IN SCHEMA core WITH (publish_via_partition_root = true);
COMMENT ON PUBLICATION pub_cbs_cdc IS 'CDC feed of all core.* tables of cbs_db for the lakehouse ingestion.';
