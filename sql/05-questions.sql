-- Questions you can ask by hand (and the same ones you will ask Claude Code in lab 7)

-- 1. Are Friday deploys riskier?
SELECT to_char(time, 'Dy') AS dow,
       count(*) AS deploys,
       round(100.0 * count(*) FILTER (WHERE status <> 'success') / count(*), 1) AS failure_pct
FROM deployments
WHERE time > now() - interval '90 days'
GROUP BY extract(dow FROM time), dow
ORDER BY extract(dow FROM time);

-- 2. Which service has the worst change failure rate this month?
SELECT service,
       sum(deploys) AS deploys,
       round(100.0 * sum(failed_deploys) / sum(deploys), 1) AS change_failure_pct
FROM dora_daily
WHERE day > now() - interval '30 days'
GROUP BY service ORDER BY change_failure_pct DESC LIMIT 5;

-- 3. MTTR by severity, last 90 days
SELECT severity,
       count(*) AS incidents,
       round(avg(extract(epoch FROM (resolved_at - time)) / 60.0)::numeric, 0) AS mttr_minutes
FROM incidents
WHERE time > now() - interval '90 days'
GROUP BY severity ORDER BY severity;

-- 4. Raw table vs continuous aggregate: same answer, compare timing with \timing on
SELECT time_bucket('1 day', time) AS day, count(*)
FROM deployments GROUP BY day ORDER BY day DESC LIMIT 7;

SELECT day, sum(deploys) FROM dora_daily GROUP BY day ORDER BY day DESC LIMIT 7;
