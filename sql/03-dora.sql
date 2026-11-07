-- Lab 5: the four DORA metrics as continuous aggregates
-- Run: psql "$TIGER_URL" -f sql/03-dora.sql

-- Deployment frequency, change failure rate and lead time, per service per day
CREATE MATERIALIZED VIEW IF NOT EXISTS dora_daily
WITH (timescaledb.continuous) AS
SELECT
  time_bucket('1 day', time)                                       AS day,
  service,
  count(*)                                                         AS deploys,
  sum(CASE WHEN status <> 'success' THEN 1 ELSE 0 END)             AS failed_deploys,
  avg(extract(epoch FROM (time - commit_time)) / 3600.0)           AS lead_time_hours
FROM deployments
GROUP BY day, service
WITH NO DATA;

-- Mean time to restore, per service per day
CREATE MATERIALIZED VIEW IF NOT EXISTS mttr_daily
WITH (timescaledb.continuous) AS
SELECT
  time_bucket('1 day', time)                                       AS day,
  service,
  count(*)                                                         AS incidents,
  avg(extract(epoch FROM (resolved_at - time)) / 60.0)             AS mttr_minutes
FROM incidents
WHERE resolved_at IS NOT NULL
GROUP BY day, service
WITH NO DATA;

-- First fill, then keep them fresh every hour
CALL refresh_continuous_aggregate('dora_daily', NULL, NULL);
CALL refresh_continuous_aggregate('mttr_daily', NULL, NULL);

SELECT add_continuous_aggregate_policy('dora_daily',
  start_offset      => INTERVAL '7 days',
  end_offset        => INTERVAL '1 hour',
  schedule_interval => INTERVAL '1 hour',
  if_not_exists     => true);

SELECT add_continuous_aggregate_policy('mttr_daily',
  start_offset      => INTERVAL '7 days',
  end_offset        => INTERVAL '1 hour',
  schedule_interval => INTERVAL '1 hour',
  if_not_exists     => true);

-- Show on screen: last 7 days, all services rolled up
SELECT
  day::date,
  sum(deploys)                                          AS deploys,
  round(100.0 * sum(failed_deploys) / sum(deploys), 1)  AS change_failure_pct,
  round(avg(lead_time_hours)::numeric, 1)               AS lead_time_h
FROM dora_daily
WHERE day > now() - interval '7 days'
GROUP BY day ORDER BY day DESC;
