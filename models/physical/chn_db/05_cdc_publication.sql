-- chn_db : logical-replication publication for CDC (Debezium / Databricks Lakeflow Connect).
-- publish_via_partition_root = true -> atm_transaction / login_event partitions are published as their parent tables.
CREATE PUBLICATION pub_chn_cdc FOR TABLES IN SCHEMA core WITH (publish_via_partition_root = true);
COMMENT ON PUBLICATION pub_chn_cdc IS 'CDC feed of all core.* tables of chn_db for the lakehouse ingestion.';
