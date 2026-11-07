-- Read the four DORA numbers for the last 7 days, all services rolled up.
-- Run: psql "$TIGER_URL" -f sql/06-read-dora.sql

-- Questions 1, 2, 3 from dora_daily
SELECT to_char(day, 'Dy DD Mon')                                  AS day,
       sum(deploys)                                                AS deploys,        -- Q1 frequency
       sum(failed_deploys)                                         AS failed,
       round(100.0 * sum(failed_deploys) / sum(deploys), 1)        AS failure_pct,    -- Q3 change failure rate
       round(avg(lead_time_hours)::numeric, 1)                     AS lead_time_h     -- Q2 lead time
FROM dora_daily
WHERE day > now() - interval '7 days'
GROUP BY day
ORDER BY day;

-- Question 4 from mttr_daily
SELECT to_char(day, 'Dy DD Mon')                                  AS day,
       sum(incidents)                                              AS incidents,
       round(avg(mttr_minutes)::numeric, 0)                        AS mttr_min        -- Q4 mean time to restore
FROM mttr_daily
WHERE day > now() - interval '7 days'
GROUP BY day
ORDER BY day;
