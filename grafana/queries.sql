-- Lab 8: Grafana panel queries (Postgres datasource, TimescaleDB option on)
-- $__timeFilter(day) is a Grafana macro

-- Panel 1: Deployment frequency (per day)
SELECT day AS "time", sum(deploys) AS deploys
FROM dora_daily WHERE $__timeFilter(day) GROUP BY day ORDER BY day;

-- Panel 2: Lead time for changes (hours)
SELECT day AS "time", round(avg(lead_time_hours)::numeric, 1) AS lead_time_h
FROM dora_daily WHERE $__timeFilter(day) GROUP BY day ORDER BY day;

-- Panel 3: Change failure rate (%)
SELECT day AS "time", round(100.0 * sum(failed_deploys) / sum(deploys), 1) AS cfr_pct
FROM dora_daily WHERE $__timeFilter(day) GROUP BY day ORDER BY day;

-- Panel 4: Mean time to restore (minutes)
SELECT day AS "time", round(avg(mttr_minutes)::numeric, 0) AS mttr_min
FROM mttr_daily WHERE $__timeFilter(day) GROUP BY day ORDER BY day;

-- Bonus table: change failure rate by service, selected range
SELECT service, sum(deploys) AS deploys,
       round(100.0 * sum(failed_deploys) / sum(deploys), 1) AS cfr_pct
FROM dora_daily WHERE $__timeFilter(day) GROUP BY service ORDER BY cfr_pct DESC;
