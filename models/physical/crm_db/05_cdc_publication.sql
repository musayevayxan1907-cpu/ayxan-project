-- crm_db : logical-replication publication for CDC (Debezium / Databricks Lakeflow Connect).
CREATE PUBLICATION pub_crm_cdc FOR TABLES IN SCHEMA core WITH (publish_via_partition_root = true);
COMMENT ON PUBLICATION pub_crm_cdc IS 'CDC feed of all core.* tables of crm_db for the lakehouse ingestion.';
