/* Structural checks - run inside EACH source database after deployment.
   Every row must show ok = true; the final DO block raises an error otherwise. */
CREATE TEMP TABLE _check AS
WITH tbl AS (
    SELECT c.oid, c.relname
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'core' AND c.relkind IN ('r', 'p') AND NOT c.relispartition
),
fk AS (
    SELECT con.conrelid, con.conkey::int2[] AS cols
    FROM pg_constraint con JOIN tbl ON tbl.oid = con.conrelid
    WHERE con.contype = 'f'
)
SELECT 'tables without primary key' AS check_name,
       (SELECT count(*) FROM tbl WHERE NOT EXISTS (SELECT 1 FROM pg_constraint p WHERE p.conrelid = tbl.oid AND p.contype = 'p')) AS issues
UNION ALL
SELECT 'tables without audit trigger',
       (SELECT count(*) FROM tbl WHERE NOT EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid = tbl.oid AND t.tgname = 'trg_' || tbl.relname || '_audit'))
UNION ALL
SELECT 'tables without no-delete trigger',
       (SELECT count(*) FROM tbl WHERE NOT EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid = tbl.oid AND t.tgname = 'trg_' || tbl.relname || '_no_delete'))
UNION ALL
SELECT 'tables without standard columns',
       (SELECT count(*) FROM tbl WHERE (SELECT count(*) FROM pg_attribute a WHERE a.attrelid = tbl.oid AND NOT a.attisdropped
                                         AND a.attname IN ('created_at','created_by','updated_at','updated_by','row_version','is_deleted','deleted_at','deleted_by')) <> 8)
UNION ALL
SELECT 'tables missing from CDC publication',
       (SELECT count(*) FROM tbl WHERE NOT EXISTS (SELECT 1 FROM pg_publication_tables pt WHERE pt.schemaname = 'core' AND pt.tablename = tbl.relname))
UNION ALL
SELECT 'foreign keys without supporting index',
       (SELECT count(*) FROM fk WHERE NOT EXISTS (
            SELECT 1 FROM pg_index i
            WHERE i.indrelid = fk.conrelid
              AND (i.indkey::int2[])[0:array_length(fk.cols, 1) - 1] = fk.cols))
UNION ALL
SELECT 'tables without table comment',
       (SELECT count(*) FROM tbl WHERE obj_description(tbl.oid, 'pg_class') IS NULL);

SELECT current_database() AS db,
       (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
         WHERE n.nspname = 'core' AND c.relkind IN ('r', 'p') AND NOT c.relispartition) AS core_tables,
       check_name, issues, issues = 0 AS ok
FROM _check;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM _check WHERE issues <> 0) THEN
        RAISE EXCEPTION 'Structural checks failed in %', current_database();
    END IF;
END $$;
