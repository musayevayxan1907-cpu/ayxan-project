-- mdm_db : logical-replication publication for CDC (Debezium / Databricks Lakeflow Connect).
-- Prerequisites (postgresql.conf): wal_level = logical, max_replication_slots >= 1, max_wal_senders >= 1.
-- Every table has a primary key, so REPLICA IDENTITY DEFAULT (the PK) is sufficient for UPDATE/DELETE events.
CREATE PUBLICATION pub_mdm_cdc FOR TABLES IN SCHEMA core WITH (publish_via_partition_root = true);
COMMENT ON PUBLICATION pub_mdm_cdc IS 'CDC feed of all core.* tables of mdm_db for the lakehouse ingestion.';
