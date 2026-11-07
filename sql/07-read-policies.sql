-- Read what the policies did. Safe to run any time, changes nothing.
-- Run: psql "$TIGER_URL" -f sql/07-read-policies.sql

-- 1. Size: the compressed chunks of deployments, before and after
SELECT pg_size_pretty(before_compression_total_bytes) AS old_chunks_before,
       pg_size_pretty(after_compression_total_bytes)  AS old_chunks_after,
       round(before_compression_total_bytes::numeric / NULLIF(after_compression_total_bytes, 0), 1) AS ratio,
       number_compressed_chunks || ' of ' || total_chunks AS chunks_compressed
FROM hypertable_columnstore_stats('deployments');

-- 2. Every chunk of both tables: age and storage type
SELECT hypertable_name,
       chunk_name,
       range_start::date,
       CASE WHEN is_compressed THEN 'columnstore' ELSE 'rowstore' END AS storage
FROM timescaledb_information.chunks
WHERE hypertable_name IN ('deployments', 'incidents')
ORDER BY hypertable_name, range_start;

-- 3. The jobs now scheduled
SELECT job_id,
       proc_name,
       hypertable_name,
       schedule_interval,
       coalesce(config->>'compress_after', config->>'drop_after') AS threshold
FROM timescaledb_information.jobs
WHERE hypertable_name IN ('deployments', 'incidents')
ORDER BY job_id;

-- 4. Whole-table sizes now
SELECT 'deployments' AS tbl, pg_size_pretty(hypertable_size('deployments')) AS size
UNION ALL
SELECT 'incidents', pg_size_pretty(hypertable_size('incidents'));
