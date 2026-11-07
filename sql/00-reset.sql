-- Reset the service to empty so any recording piece can start from a clean state.
-- Run: psql "$TIGER_URL" -f sql/00-reset.sql
DROP MATERIALIZED VIEW IF EXISTS dora_daily CASCADE;
DROP MATERIALIZED VIEW IF EXISTS mttr_daily CASCADE;
DROP TABLE IF EXISTS deployments CASCADE;
DROP TABLE IF EXISTS incidents CASCADE;
SELECT 'clean' AS state, count(*) AS hypertables FROM timescaledb_information.hypertables;
