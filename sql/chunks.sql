-- Why 7 chunks for 6 months of data: the boundaries sit on a fixed 30-day grid.
-- Run: psql "$TIGER_URL" -f sql/chunks.sql
SELECT chunk_name,
       range_start::date,
       range_end::date,
       range_end::date - range_start::date AS days
FROM timescaledb_information.chunks
WHERE hypertable_name = 'deployments'
ORDER BY range_start;
