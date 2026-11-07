-- Lab 6: think like an SRE. Compress old chunks, drop data you no longer need.
-- Run: psql "$TIGER_URL" -f sql/04-policies.sql

-- Before
SELECT pg_size_pretty(hypertable_size('deployments')) AS deployments_before,
       pg_size_pretty(hypertable_size('incidents'))   AS incidents_before;

-- Tiger Cloud adds a default 7-day columnstore policy to every hypertable.
-- deployments: replace it with an explicit 30-day policy.
-- incidents: remove it. ~1,600 rows is too small to benefit; compressing tiny chunks makes them bigger.
CALL remove_columnstore_policy('deployments', if_exists => true);
CALL remove_columnstore_policy('incidents',   if_exists => true);
CALL add_columnstore_policy('deployments', after => INTERVAL '30 days');

-- Do not wait for the job during the recording: convert the old chunks now.
-- Tolerant per chunk, because the default job may already be working on one.
DO $$
DECLARE c regclass;
BEGIN
  FOR c IN SELECT show_chunks('deployments', older_than => INTERVAL '30 days') LOOP
    BEGIN
      CALL convert_to_columnstore(c, if_not_columnstore => true);
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'skipped %: %', c, SQLERRM;
    END;
  END LOOP;
END $$;

-- After: the compressed chunks themselves
SELECT pg_size_pretty(before_compression_total_bytes) AS chunks_before,
       pg_size_pretty(after_compression_total_bytes)  AS chunks_after,
       round(before_compression_total_bytes::numeric / NULLIF(after_compression_total_bytes, 0), 1) AS ratio
FROM hypertable_columnstore_stats('deployments');

SELECT hypertable_name,
       count(*) FILTER (WHERE is_compressed) AS compressed_chunks,
       count(*)                              AS total_chunks
FROM timescaledb_information.chunks
WHERE hypertable_name = 'deployments'
GROUP BY hypertable_name;

SELECT pg_size_pretty(hypertable_size('deployments')) AS deployments_after;

-- Keep raw events for 12 months; the daily aggregates keep the history
SELECT add_retention_policy('deployments', INTERVAL '12 months', if_not_exists => true);
SELECT add_retention_policy('incidents',   INTERVAL '12 months', if_not_exists => true);

SELECT job_id, proc_name, hypertable_name, schedule_interval
FROM timescaledb_information.jobs
WHERE hypertable_name IN ('deployments', 'incidents');
