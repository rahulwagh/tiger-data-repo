-- Lab 3: hypertables for deployment and incident events
-- Run: psql "$TIGER_URL" -f sql/01-schema.sql

CREATE TABLE IF NOT EXISTS deployments (
  time         timestamptz NOT NULL,          -- when the deploy finished
  service      text        NOT NULL,
  env          text        NOT NULL,
  version      text,
  commit_time  timestamptz NOT NULL,          -- when the change was committed (lead time)
  status       text        NOT NULL,          -- success | failed | rolled_back
  duration_s   integer
) WITH (
  tsdb.hypertable,
  tsdb.partition_column = 'time',
  tsdb.chunk_interval   = '30 days',          -- bigger chunks compress better at this volume
  tsdb.segmentby        = 'service',
  tsdb.orderby          = 'time DESC'
);

CREATE TABLE IF NOT EXISTS incidents (
  time              timestamptz NOT NULL,     -- when the incident was opened
  service           text        NOT NULL,
  severity          text        NOT NULL,     -- sev1 | sev2 | sev3
  resolved_at       timestamptz,
  caused_by_deploy  boolean     NOT NULL DEFAULT false
) WITH (
  tsdb.hypertable,
  tsdb.partition_column = 'time',
  tsdb.chunk_interval   = '30 days',          -- bigger chunks compress better at this volume
  tsdb.segmentby        = 'service',
  tsdb.orderby          = 'time DESC'
);

-- Show on screen: both are hypertables, chunked by time
SELECT hypertable_name, num_chunks, compression_enabled
FROM timescaledb_information.hypertables;
