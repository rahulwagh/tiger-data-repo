-- Lab 4: six months of deployment and incident events, pure SQL, no Python
-- Run: psql "$TIGER_URL" -f sql/02-generate.sql
-- Friday deploys fail more often on purpose, so Claude Code has something real to find.

WITH services(service) AS (
  VALUES ('api'), ('web'), ('auth'), ('billing'), ('search'), ('worker'),
         ('notifications'), ('gateway'), ('reports'), ('inventory'),
         ('checkout'), ('payments'), ('catalog'), ('pricing'), ('orders'),
         ('shipping'), ('recommendations'), ('analytics'), ('email'), ('sms'),
         ('ledger'), ('fraud'), ('identity'), ('profiles'), ('uploads'),
         ('media'), ('scheduler'), ('exports'), ('webhooks'), ('admin')
),
slots AS (
  SELECT t, service
  FROM generate_series(now() - interval '180 days', now(), interval '1 hour') AS t
  CROSS JOIN services
),
deploys AS (
  SELECT
    t + random() * interval '1 hour'                             AS time,
    service,
    'prod'                                                       AS env,
    random()                                                     AS r_status,
    random() * interval '48 hours' + interval '15 minutes'       AS lead,
    (60 + random() * 600)::int                                   AS duration_s
  FROM slots
  WHERE random() < 0.5                                           -- ~12 deploys per service per day
)
INSERT INTO deployments (time, service, env, version, commit_time, status, duration_s)
SELECT
  time,
  service,
  env,
  'v' || to_char(time, 'YYMMDD') || '.' || (floor(random() * 90) + 10)::int,
  time - lead,
  CASE
    WHEN r_status < (CASE WHEN extract(dow FROM time) = 5 THEN 0.16 ELSE 0.06 END) THEN 'failed'
    WHEN r_status < (CASE WHEN extract(dow FROM time) = 5 THEN 0.22 ELSE 0.09 END) THEN 'rolled_back'
    ELSE 'success'
  END,
  duration_s
FROM deploys;

WITH services(service) AS (
  VALUES ('api'), ('web'), ('auth'), ('billing'), ('search'), ('worker'),
         ('notifications'), ('gateway'), ('reports'), ('inventory'),
         ('checkout'), ('payments'), ('catalog'), ('pricing'), ('orders'),
         ('shipping'), ('recommendations'), ('analytics'), ('email'), ('sms'),
         ('ledger'), ('fraud'), ('identity'), ('profiles'), ('uploads'),
         ('media'), ('scheduler'), ('exports'), ('webhooks'), ('admin')
),
slots AS (
  SELECT t, service
  FROM generate_series(now() - interval '180 days', now(), interval '12 hours') AS t
  CROSS JOIN services
),
opened AS (
  SELECT
    t + random() * interval '12 hours'                           AS time,
    service,
    (ARRAY['sev1','sev2','sev3'])[1 + floor(random() * 3)::int]  AS severity,
    (10 + random() * 230) * interval '1 minute'                  AS ttr,
    random() < 0.4                                               AS caused_by_deploy
  FROM slots
  WHERE random() < 0.15                                          -- ~1 incident per service per 3 days
)
INSERT INTO incidents (time, service, severity, resolved_at, caused_by_deploy)
SELECT time, service, severity, time + ttr, caused_by_deploy
FROM opened;

-- Show on screen
SELECT 'deployments' AS tbl, count(*) FROM deployments
UNION ALL
SELECT 'incidents', count(*) FROM incidents;

SELECT hypertable_name, num_chunks FROM timescaledb_information.hypertables;
