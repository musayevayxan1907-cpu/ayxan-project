/* =====================================================================================
   Shared physical conventions - run INSIDE EVERY source database, right after the
   database is created (see scripts/deploy-all.ps1).
   Target: PostgreSQL 18

   Provides:
     * schema core                              - all operational tables live here
     * core.create_lookup()                     - creates a standard code/lookup table
     * core.fn_set_audit_columns()              - maintains created_at/by, updated_at/by, row_version, deleted_at/by
     * core.fn_block_hard_delete()              - forbids physical DELETE (soft delete only)
     * core.fn_capture_status_history()         - writes <entity>_status_history rows
     * core.apply_standard_columns()            - adds audit + soft-delete columns and triggers to every table
     * core.create_missing_fk_indexes()         - indexes every FK that has no supporting index
     * core.ensure_monthly_partitions()         - creates monthly range partitions + default partition

   Session settings honoured by the triggers (set by the application per transaction):
     SET LOCAL app.username          = 'jdoe';        -- who is acting (falls back to session_user)
     SET LOCAL app.change_reason     = 'court order'; -- reason written to status history
     SET LOCAL app.allow_hard_delete = 'on';          -- DBA-only escape hatch for physical deletes
   ===================================================================================== */

CREATE SCHEMA IF NOT EXISTS core;
COMMENT ON SCHEMA core IS 'Operational (OLTP) tables of this source system.';

/* -------------------------------------------------------------------------------------
   1. Lookup (code list) tables
   ------------------------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE core.create_lookup(p_table text, p_comment text)
LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE format($f$
        CREATE TABLE IF NOT EXISTS core.%1$I (
            code        varchar(30)  NOT NULL,
            name_en     varchar(150) NOT NULL,
            name_az     varchar(150),
            description varchar(500),
            sort_order  smallint     NOT NULL DEFAULT 0,
            is_active   boolean      NOT NULL DEFAULT true,
            CONSTRAINT %2$I PRIMARY KEY (code),
            CONSTRAINT %3$I CHECK (code ~ '^[A-Z0-9_]+$')
        )$f$, p_table, 'pk_' || p_table, 'ck_' || p_table || '_code');
    EXECUTE format('COMMENT ON TABLE core.%I IS %L', p_table, 'Lookup: ' || p_comment);
    EXECUTE format('COMMENT ON COLUMN core.%I.name_az IS %L', p_table, 'Azerbaijani label (to be populated by the business).');
END $$;

/* -------------------------------------------------------------------------------------
   2. Audit columns trigger
   ------------------------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION core.fn_set_audit_columns()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    v_user varchar(100) := coalesce(nullif(current_setting('app.username', true), ''), session_user);
BEGIN
    IF TG_OP = 'INSERT' THEN
        NEW.created_at  := coalesce(NEW.created_at, now());
        NEW.created_by  := coalesce(NEW.created_by, v_user);
        NEW.updated_at  := NEW.created_at;
        NEW.updated_by  := NEW.created_by;
        NEW.row_version := 1;
    ELSE
        NEW.created_at  := OLD.created_at;
        NEW.created_by  := OLD.created_by;
        NEW.updated_at  := now();
        NEW.updated_by  := CASE WHEN NEW.updated_by IS DISTINCT FROM OLD.updated_by
                                THEN NEW.updated_by ELSE v_user END;
        NEW.row_version := OLD.row_version + 1;
    END IF;

    IF NEW.is_deleted THEN
        IF TG_OP = 'INSERT' OR NOT OLD.is_deleted THEN
            NEW.deleted_at := coalesce(NEW.deleted_at, now());
            NEW.deleted_by := coalesce(NEW.deleted_by, v_user);
        END IF;
    ELSE
        NEW.deleted_at := NULL;
        NEW.deleted_by := NULL;
    END IF;
    RETURN NEW;
END $$;

/* -------------------------------------------------------------------------------------
   3. Soft delete enforcement
   ------------------------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION core.fn_block_hard_delete()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF coalesce(current_setting('app.allow_hard_delete', true), 'off') <> 'on' THEN
        RAISE EXCEPTION 'Physical DELETE on %.% is not allowed - set is_deleted = true instead',
                        TG_TABLE_SCHEMA, TG_TABLE_NAME
              USING ERRCODE = 'P0001';
    END IF;
    RETURN OLD;
END $$;

/* -------------------------------------------------------------------------------------
   4. Status history capture
      Usage: CREATE TRIGGER ... AFTER INSERT OR UPDATE OF <status_col> ON core.<entity>
             FOR EACH ROW EXECUTE FUNCTION core.fn_capture_status_history('<status_col>', '<history_table>', '<entity_pk_col>');
      The history table must have: <entity_pk_col>, previous_status, new_status, changed_at, changed_by, change_reason.
      change_reason = NEW.status_reason if that column exists, else the session setting app.change_reason.
   ------------------------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION core.fn_capture_status_history()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    v_status_col text  := TG_ARGV[0];
    v_hist_table text  := TG_ARGV[1];
    v_key_col    text  := TG_ARGV[2];
    v_new        jsonb := to_jsonb(NEW);
    v_old_status text;
    v_new_status text  := v_new ->> v_status_col;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        v_old_status := to_jsonb(OLD) ->> v_status_col;
        IF v_old_status IS NOT DISTINCT FROM v_new_status THEN
            RETURN NULL;
        END IF;
    END IF;

    EXECUTE format(
        'INSERT INTO %I.%I (%I, previous_status, new_status, changed_at, changed_by, change_reason, created_by)
         VALUES ($1, $2, $3, now(), $4, $5, $4)',
        TG_TABLE_SCHEMA, v_hist_table, v_key_col)
    USING (v_new ->> v_key_col)::bigint,
          v_old_status,
          v_new_status,
          v_new ->> 'updated_by',
          coalesce(v_new ->> 'status_reason', nullif(current_setting('app.change_reason', true), ''));
    RETURN NULL;
END $$;

/* -------------------------------------------------------------------------------------
   5. Standard columns + audit/no-delete triggers on every (non-partition) table of a schema
   ------------------------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE core.apply_standard_columns(p_schema text DEFAULT 'core')
LANGUAGE plpgsql AS $$
DECLARE
    r record;
BEGIN
    FOR r IN
        SELECT c.oid::regclass AS tbl, c.relname
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = p_schema
          AND c.relkind IN ('r', 'p')
          AND NOT c.relispartition
        ORDER BY c.relname
    LOOP
        EXECUTE format($f$
            ALTER TABLE %s
              ADD COLUMN IF NOT EXISTS created_at  timestamptz  NOT NULL DEFAULT now(),
              ADD COLUMN IF NOT EXISTS created_by  varchar(100),
              ADD COLUMN IF NOT EXISTS updated_at  timestamptz  NOT NULL DEFAULT now(),
              ADD COLUMN IF NOT EXISTS updated_by  varchar(100),
              ADD COLUMN IF NOT EXISTS row_version integer      NOT NULL DEFAULT 1,
              ADD COLUMN IF NOT EXISTS is_deleted  boolean      NOT NULL DEFAULT false,
              ADD COLUMN IF NOT EXISTS deleted_at  timestamptz,
              ADD COLUMN IF NOT EXISTS deleted_by  varchar(100)$f$, r.tbl);

        EXECUTE format('COMMENT ON COLUMN %s.created_at  IS %L', r.tbl, 'Audit: row creation time (UTC-aware).');
        EXECUTE format('COMMENT ON COLUMN %s.created_by  IS %L', r.tbl, 'Audit: user/service that created the row (app.username or session_user).');
        EXECUTE format('COMMENT ON COLUMN %s.updated_at  IS %L', r.tbl, 'Audit: last modification time; CDC watermark candidate.');
        EXECUTE format('COMMENT ON COLUMN %s.updated_by  IS %L', r.tbl, 'Audit: user/service of the last modification.');
        EXECUTE format('COMMENT ON COLUMN %s.row_version IS %L', r.tbl, 'Optimistic-locking version, incremented on every update.');
        EXECUTE format('COMMENT ON COLUMN %s.is_deleted  IS %L', r.tbl, 'Soft-delete flag; physical deletes are blocked.');
        EXECUTE format('COMMENT ON COLUMN %s.deleted_at  IS %L', r.tbl, 'Soft-delete time.');
        EXECUTE format('COMMENT ON COLUMN %s.deleted_by  IS %L', r.tbl, 'Soft-delete user.');

        EXECUTE format('DROP TRIGGER IF EXISTS %I ON %s', 'trg_' || r.relname || '_audit', r.tbl);
        EXECUTE format('CREATE TRIGGER %I BEFORE INSERT OR UPDATE ON %s FOR EACH ROW EXECUTE FUNCTION core.fn_set_audit_columns()',
                       'trg_' || r.relname || '_audit', r.tbl);

        EXECUTE format('DROP TRIGGER IF EXISTS %I ON %s', 'trg_' || r.relname || '_no_delete', r.tbl);
        EXECUTE format('CREATE TRIGGER %I BEFORE DELETE ON %s FOR EACH ROW EXECUTE FUNCTION core.fn_block_hard_delete()',
                       'trg_' || r.relname || '_no_delete', r.tbl);
    END LOOP;
END $$;

/* -------------------------------------------------------------------------------------
   6. Index every foreign key that has no index starting with the FK columns
   ------------------------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE core.create_missing_fk_indexes(p_schema text DEFAULT 'core')
LANGUAGE plpgsql AS $$
DECLARE
    r      record;
    v_name text;
BEGIN
    FOR r IN
        SELECT c.conrelid                                              AS tbl_oid,
               c.conrelid::regclass                                    AS tbl,
               cl.relname,
               string_agg(quote_ident(a.attname), ', ' ORDER BY k.ord) AS cols,
               string_agg(a.attname, '_' ORDER BY k.ord)               AS col_names,
               array_agg(k.attnum ORDER BY k.ord)::int2[]              AS attnums
        FROM pg_constraint c
        JOIN pg_class      cl ON cl.oid = c.conrelid
        JOIN pg_namespace  n  ON n.oid  = cl.relnamespace
        CROSS JOIN LATERAL unnest(c.conkey) WITH ORDINALITY AS k(attnum, ord)
        JOIN pg_attribute  a  ON a.attrelid = c.conrelid AND a.attnum = k.attnum
        WHERE c.contype = 'f'
          AND n.nspname = p_schema
          AND NOT cl.relispartition
        GROUP BY c.conrelid, cl.relname, c.conname
    LOOP
        IF NOT EXISTS (
            SELECT 1
            FROM pg_index i
            WHERE i.indrelid = r.tbl_oid
              AND (i.indkey::int2[])[0:array_length(r.attnums, 1) - 1] = r.attnums
        ) THEN
            v_name := left('ix_' || r.relname || '__' || r.col_names, 63);
            EXECUTE format('CREATE INDEX IF NOT EXISTS %I ON %s (%s)', v_name, r.tbl, r.cols);
        END IF;
    END LOOP;
END $$;

/* -------------------------------------------------------------------------------------
   7. Monthly range partitions (+ DEFAULT partition) for high-volume append-only tables
   ------------------------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE core.ensure_monthly_partitions(p_parent regclass, p_from date, p_months integer)
LANGUAGE plpgsql AS $$
DECLARE
    v_parent text;
    v_start  date;
    i        integer;
BEGIN
    SELECT relname INTO v_parent FROM pg_class WHERE oid = p_parent;

    FOR i IN 0 .. p_months - 1 LOOP
        v_start := (date_trunc('month', p_from) + make_interval(months => i))::date;
        EXECUTE format('CREATE TABLE IF NOT EXISTS core.%I PARTITION OF %s FOR VALUES FROM (%L) TO (%L)',
                       v_parent || '_p' || to_char(v_start, 'YYYYMM'),
                       p_parent, v_start, (v_start + interval '1 month')::date);
    END LOOP;

    EXECUTE format('CREATE TABLE IF NOT EXISTS core.%I PARTITION OF %s DEFAULT',
                   v_parent || '_pdefault', p_parent);
END $$;
