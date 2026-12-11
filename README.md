# Postgres for DevOps Engineers: a DORA metrics platform on Tiger Cloud

[![Postgres for DevOps Engineers: the workshop video](https://img.youtube.com/vi/iTjA_uJ0qR0/maxresdefault.jpg)](https://youtu.be/iTjA_uJ0qR0)

**▶ Watch the workshop: https://youtu.be/iTjA_uJ0qR0** (nine labs, about an hour, every command in this repo)

Your deploys and incidents are time-series data, and a plain Postgres table gets slower every month you keep
them. In this hands-on workshop you take **one Postgres database on Tiger Cloud** and make it do the whole job:

- **TimescaleDB** slices the tables by time (hypertables), so "last week" reads one slice instead of six months
- **Compression and retention policies** make old data 3.9× smaller and drop the very old on a schedule, with zero manual deletes
- **Continuous aggregates** compute the four DORA metrics by themselves, every hour
- **Claude Code + Tiger MCP** answers questions about the data in plain English, and finds on its own that Friday deploys fail about 2.3× more often
- **Grafana** puts the four DORA panels on a screen the whole team can read

No second database, no pipeline, no new query language. Everything is SQL you already know plus a handful of
TimescaleDB functions.

> **Start here.** Sign up for Tiger Cloud with this link to get the **$1,000 credit, 30 days, no credit card**:
> **https://www.tigerdata.com/go/kol**. Every lab below runs on that service. Then try the other workshops at
> https://github.com/timescale/TigerData-Workshops.

---

## Contents

1. [What you build](#what-you-build)
2. [The nine labs](#the-nine-labs)
3. [Prerequisites](#prerequisites)
4. [Setup](#setup)
5. [Lab by lab](#lab-by-lab)
6. [The data model](#the-data-model)
7. [What is in the repo](#what-is-in-the-repo)
8. [Troubleshooting](#troubleshooting)
9. [Start over, or clean up](#start-over-or-clean-up)
10. [FAQ](#faq)

---

## What you build

```mermaid
flowchart LR
    subgraph src["Your DevOps tooling"]
        D["CI/CD<br/>deploy events"]
        I["Incident tool<br/>incident events"]
    end

    subgraph pg["One Postgres on Tiger Cloud (TimescaleDB)"]
        direction TB
        H1[("deployments<br/>hypertable, 30-day chunks")]
        H2[("incidents<br/>hypertable, 30-day chunks")]
        CA["Continuous aggregates<br/>dora_daily · mttr_daily<br/>refreshed every hour"]
        POL["Policies<br/>columnstore after 30 days<br/>drop after 12 months"]
        H1 --> CA
        H2 --> CA
        POL -.-> H1
        POL -.-> H2
    end

    subgraph out["Who reads it"]
        AI["Claude Code<br/>through Tiger MCP"]
        G["Grafana<br/>DORA dashboard"]
    end

    D --> H1
    I --> H2
    CA --> G
    H1 --> AI
    CA --> AI
```

The four DORA metrics the platform answers:

| # | Question | Metric | Comes from |
|---|---|---|---|
| 1 | How often do we ship? | Deployment frequency | `dora_daily.deploys` |
| 2 | How long from commit to production? | Lead time for changes | `dora_daily.lead_time_hours` |
| 3 | How often does a deploy break something? | Change failure rate | `dora_daily.failed_deploys / deploys` |
| 4 | How fast do we recover? | Mean time to restore | `mttr_daily.mttr_minutes` |

Three come from the `deployments` table, one from `incidents`. Most teams cannot answer all four. After Lab 5,
yours can.

---

## The nine labs

Chapter timestamps match the video.

| Time | Lab | What happens | Files |
|---|---|---|---|
| 0:00 | Intro | What you will build, and why a plain table is the wrong shape for this data | |
| 2:15 | Sign up | Tiger Cloud sign-up and the $1,000 credit | |
| 2:51 | **Lab 1** · Tiger Data setup | Create the service, get the connection string, install `psql`, connect | `.env.example` |
| 11:15 | **Lab 2** · Why DevOps data is time-series | Every deploy and incident is an event with a timestamp; what that means for storage | `slides/` |
| 13:11 | **Lab 3** · Create the tables, meet TimescaleDB and hypertables | Two tables that are also hypertables; chunks you never create by hand | `sql/01-schema.sql` |
| 18:07 | **Lab 4** · Fill the drawers with six months of events | 30 services, 180 days, 64,800 rows, pure SQL; the Friday effect is planted here | `sql/02-generate.sql`, `sql/chunks.sql` |
| 23:52 | **Lab 5** · The four questions, answered by two views | Continuous aggregates compute DORA every hour | `sql/03-dora.sql`, `sql/06-read-dora.sql` |
| 32:27 | **Lab 6** · Think like an SRE: shrink the old, throw away the very old | Columnstore compression and retention policies | `sql/04-policies.sql`, `sql/07-read-policies.sql` |
| 40:03 | **Lab 7** · Hand the database to an AI | Claude Code talks to Tiger Cloud through Tiger MCP | `sql/05-questions.sql` |
| 54:57 | **Lab 8** · The screen on the wall | Grafana data source, dashboard import, the four panels with elite benchmarks | `grafana/` |
| 1:03:42 | **Lab 9** · What you built | The architecture, top to bottom | |

---

## Prerequisites

| What | Why | How to get it |
|---|---|---|
| A Tiger Cloud account | The database. Free with the credit. | https://www.tigerdata.com/go/kol |
| `psql` | The Postgres command-line client. You only need the client, not a local server. | See below |
| Docker (Lab 8 only) | Runs Grafana locally in one command | https://docs.docker.com/get-docker/ |
| Claude Code (Lab 7 only) | The AI assistant that will query your database | https://docs.anthropic.com/en/docs/claude-code |
| Tiger CLI (Lab 7 only) | Installs Tiger MCP and stores the service password for it | Installed in Lab 7 |

### Installing `psql` only

| OS | Command |
|---|---|
| macOS (Homebrew) | `brew install libpq && brew link --force libpq` |
| Windows (winget) | `winget install --id PostgreSQL.PostgreSQL.17 -e`, then add `C:\Program Files\PostgreSQL\17\bin` to your PATH |
| Debian / Ubuntu | `sudo apt install -y postgresql-client` |
| Fedora | `sudo dnf install -y postgresql` |

The `brew link --force` on macOS matters. Homebrew keeps `libpq` out of your PATH by default, and without that
line `psql` says *command not found* even though the install succeeded.

Check it works:

```bash
psql --version
```

---

## Setup

1. **Create a service** in the Tiger Cloud console. The smallest size is enough. Copy its connection string; it
   looks like `postgres://tsdbadmin:PASSWORD@HOST:PORT/tsdb?sslmode=require`.
2. **Clone this repo** and put the connection string in `.env`:

   ```bash
   git clone https://github.com/rahulwagh/tiger-data-repo.git
   cd tiger-data-repo
   cp .env.example .env
   # paste your connection string into .env, then:
   source .env
   ```

   PowerShell: `$env:TIGER_URL = "postgres://..."`.

   `.env` is git-ignored. Never commit it; the password is in it.
3. **Check the connection:**

   ```bash
   psql "$TIGER_URL" -c "SELECT version();"
   ```

   You should see a PostgreSQL version line. If you see `psql: error: connection ... SSL`, see
   [Troubleshooting](#troubleshooting).

Every script in `sql/` is run the same way: `psql "$TIGER_URL" -f sql/<file>.sql`. Each script prints a short
"show on screen" result at the end so you know it worked.

---

## Lab by lab

### Lab 1 · Tiger Data setup

In the video: sign up, create the service, copy the connection string, install `psql`, connect. On this side of
the screen that is the [Setup](#setup) section above. Keep the service for the rest of the workshop.

### Lab 2 · Why DevOps data is time-series

No code. The idea: a deploy, a rollback, an incident, a resolution are all **events with a timestamp** that
arrive constantly and are read mostly by time ("last week", "this quarter"). A plain Postgres table treats a row
from May and a row from today the same way, so every query reads six months to answer a question about seven
days, and the table never stops growing. TimescaleDB keeps the table a normal Postgres table but **slices it by
time** underneath. The slides are in `slides/index.html`; open the file in a browser and use the arrow keys.

### Lab 3 · Create the tables, meet TimescaleDB and hypertables

```bash
psql "$TIGER_URL" -f sql/01-schema.sql
```

Two ordinary `CREATE TABLE` statements with one extra `WITH (...)` block each:

```sql
CREATE TABLE IF NOT EXISTS deployments (
  time         timestamptz NOT NULL,   -- when the deploy finished
  service      text        NOT NULL,
  env          text        NOT NULL,
  version      text,
  commit_time  timestamptz NOT NULL,   -- when the change was committed (lead time)
  status       text        NOT NULL,   -- success | failed | rolled_back
  duration_s   integer
) WITH (
  tsdb.hypertable,
  tsdb.partition_column = 'time',
  tsdb.chunk_interval   = '30 days',
  tsdb.segmentby        = 'service',
  tsdb.orderby          = 'time DESC'
);
```

What each setting does:

| Setting | Meaning |
|---|---|
| `tsdb.hypertable` | Make this table a hypertable: one table to you, many time slices (chunks) underneath |
| `tsdb.partition_column = 'time'` | Slice by this column |
| `tsdb.chunk_interval = '30 days'` | One chunk per 30 days. Bigger chunks compress better at this data volume |
| `tsdb.segmentby = 'service'` | When a chunk is compressed, group rows by service so "this service, this month" stays fast |
| `tsdb.orderby = 'time DESC'` | Inside each group, keep rows ordered by time, newest first |

The script ends by listing both hypertables with their chunk counts (zero, until Lab 4). You will never run
`CREATE CHUNK`; chunks appear by themselves as rows arrive.

### Lab 4 · Fill the drawers with six months of events

```bash
psql "$TIGER_URL" -f sql/02-generate.sql
psql "$TIGER_URL" -f sql/chunks.sql
```

No Python, no CSV. One SQL script invents a 30-service company and 180 days of history:

- **Deployments:** for every service and every hour of the last 180 days, flip a coin (`random() < 0.5`). Heads
  is a deploy. That gives about 12 deploys per service per day, about 360 a day in total, about 64,800 rows over
  six months. Each deploy gets a commit time 15 minutes to 48 hours earlier (that is the lead time), a
  duration, a version string, and a status.
- **The planted Friday effect:** on Fridays (`extract(dow FROM time) = 5`) 16 % of deploys fail and a further
  6 % are rolled back; on other days 6 % and 3 %. Nobody tells Claude Code this in Lab 7. It finds it.
- **Incidents:** every 12 hours per service, a 15 % chance of an incident with a random severity, resolved 10
  minutes to 4 hours later, 40 % of them caused by a deploy. About 1,600 rows.

`chunks.sql` then shows why 180 days became **seven** chunks, not six: chunk boundaries sit on a fixed 30-day
grid, so the first and last chunks are partial.

Your numbers will differ a little from the video because of `random()`. The shape will not.

### Lab 5 · The four questions, answered by two views

```bash
psql "$TIGER_URL" -f sql/03-dora.sql
psql "$TIGER_URL" -f sql/06-read-dora.sql
```

A **continuous aggregate** is a materialized view that TimescaleDB keeps up to date for you, incrementally, on a
schedule. Two of them answer all four DORA questions:

```sql
CREATE MATERIALIZED VIEW dora_daily WITH (timescaledb.continuous) AS
SELECT time_bucket('1 day', time) AS day, service,
       count(*)                                              AS deploys,          -- Q1
       sum(CASE WHEN status <> 'success' THEN 1 ELSE 0 END)  AS failed_deploys,   -- Q3
       avg(extract(epoch FROM (time - commit_time)) / 3600.0) AS lead_time_hours  -- Q2
FROM deployments GROUP BY day, service;

CREATE MATERIALIZED VIEW mttr_daily WITH (timescaledb.continuous) AS
SELECT time_bucket('1 day', time) AS day, service,
       count(*)                                               AS incidents,
       avg(extract(epoch FROM (resolved_at - time)) / 60.0)   AS mttr_minutes     -- Q4
FROM incidents WHERE resolved_at IS NOT NULL GROUP BY day, service;
```

`time_bucket('1 day', time)` is the one new function: it rounds every timestamp down to its day. The script
fills both views once (`refresh_continuous_aggregate`) and then adds a **refresh policy** that re-computes the
last seven days every hour. New deploys landing in `deployments` show up in `dora_daily` within the hour, and
nothing in your CI/CD has to know about it.

`06-read-dora.sql` reads the last seven days rolled up across all services: deploys per day, failure
percentage, lead time in hours, incidents and mean time to restore in minutes. Expect roughly 360 deploys a day,
about a day of lead time, around 10 % failures, and about two hours to restore.

### Lab 6 · Think like an SRE: shrink the old, throw away the very old

```bash
psql "$TIGER_URL" -f sql/04-policies.sql
psql "$TIGER_URL" -f sql/07-read-policies.sql
```

Two rules every SRE ends up writing by hand, now written once and run by the database:

**Rule 1: compress what is older than 30 days.** TimescaleDB's **columnstore** rewrites a chunk column by
column instead of row by row, which compresses repetitive event data very well. The script replaces Tiger
Cloud's default 7-day policy with an explicit 30-day one on `deployments`, converts the chunks that already
qualify so you do not have to wait for the job, and prints before and after sizes. In the video the old chunks
went from about 6.5 MB to under 2 MB, **3.9× smaller**. The chunks stay queryable; nothing about your SQL changes.

```sql
CALL add_columnstore_policy('deployments', after => INTERVAL '30 days');
```

On `incidents` the policy is removed instead: about 1,600 rows is too small to benefit, and compressing tiny
chunks can make them bigger. Compression is a tool, not a reflex.

**Rule 2: drop what is older than 12 months.** A **retention policy** drops whole chunks once they age past the
threshold. Dropping a chunk is a metadata operation, not a `DELETE` that scans and bloats the table. The daily
aggregates keep the history, so you lose the raw rows and keep the numbers.

```sql
SELECT add_retention_policy('deployments', INTERVAL '12 months');
SELECT add_retention_policy('incidents',   INTERVAL '12 months');
```

`07-read-policies.sql` is read-only and safe to run any time: the compression ratio, every chunk's storage type
(`rowstore` or `columnstore`), the scheduled jobs with their thresholds, and the whole-table sizes.

### Lab 7 · Hand the database to an AI

Tiger MCP is a Model Context Protocol server that gives an AI assistant a small set of tools: list services,
inspect the schema, run a query. Claude Code uses it like a remote control for your database, and asks before
every tool call.

```bash
curl -fsSL https://cli.tigerdata.com | sh     # Tiger CLI
tiger auth login
tiger mcp install                             # registers Tiger MCP with Claude Code
tiger db save-password <your-service-name>    # stored locally for the MCP server
tiger db ping <your-service-name>
mkdir -p ~/tiger-demo && cd ~/tiger-demo && claude --permission-mode default
```

Start Claude Code from an **empty folder**, so it has to find the Friday effect in the data and cannot read it
in `sql/02-generate.sql`. Then ask, in plain English, roughly in this order:

1. What tools do you have from Tiger MCP?
2. What tables and continuous aggregates exist here? Summarise them.
3. Which service had the highest change failure rate in the last 30 days?
4. Are deployments on Fridays more likely to fail than on Mondays? Show me the SQL you ran.
5. Check the chunk sizes and the segment-by column on `deployments` and suggest improvements.

In the video, question 4 came back with: Friday deploys fail at 21.3 %, Mondays at 9.2 %, about 2.3 times as
often, every other weekday between 8.8 % and 9.2 %, so Friday is the sole outlier. Claude wrote and ran the
day-of-week query itself. The same questions as plain SQL are in `sql/05-questions.sql`, so you can check its
work.

### Lab 8 · The screen on the wall

With Docker running:

```bash
docker run -d --name grafana -p 3000:3000 grafana/grafana
source .env && python3 grafana/setup.py
open http://localhost:3000/d/dora-metrics        # Windows: start http://localhost:3000/d/dora-metrics
```

Sign in with `admin` / `admin` and skip the password change (or change it and set `GRAFANA_AUTH=admin:newpass`
in `.env` before running the script again).

`setup.py` does two things through Grafana's HTTP API, using only the Python standard library:

1. Creates (or updates) a **PostgreSQL data source** called `TigerCloud` from your `TIGER_URL`, with SSL required
   and the **TimescaleDB** option switched on. The password is read from `TIGER_URL` and sent only to your
   local Grafana; it is never printed.
2. Imports `grafana/dora-dashboard.json`.

The dashboard has five panels, all reading the continuous aggregates, never the raw tables:

| Panel | Query | Benchmark line |
|---|---|---|
| Deployment frequency · deploys per day | `sum(deploys)` from `dora_daily` | |
| Lead time for changes · hours | `avg(lead_time_hours)` from `dora_daily` | 24 h (elite) |
| Change failure rate · % | `failed_deploys / deploys` from `dora_daily` | 15 % (elite) |
| Mean time to restore · minutes | `avg(mttr_minutes)` from `mttr_daily` | 60 min (elite) |
| Change failure rate by service · table | per-service `dora_daily` over the selected range | |

The weekly spikes crossing the red line in the change-failure panel are the Fridays, the same effect Claude found
in Lab 7. The panel queries are in `grafana/queries.sql` if you want to build the dashboard by hand
(Connections → Data sources → Add PostgreSQL, tick TimescaleDB, then paste the queries). Add `&kiosk` to the URL
for a full-screen wall display.

### Lab 9 · What you built

Read the [architecture](#what-you-build) top to bottom. Events land in two hypertables, policies keep them small,
two continuous aggregates turn them into the four DORA numbers every hour, and both an AI and a dashboard read
the result. One Postgres.

---

## The data model

### `deployments` (hypertable, 30-day chunks, segment by `service`)

| Column | Type | Meaning |
|---|---|---|
| `time` | timestamptz | When the deploy finished. Partition column. |
| `service` | text | One of 30 services (`api`, `web`, `auth`, `billing`, …) |
| `env` | text | Always `prod` in the generated data |
| `version` | text | `vYYMMDD.NN` |
| `commit_time` | timestamptz | When the change was committed. `time - commit_time` is the lead time |
| `status` | text | `success`, `failed` or `rolled_back`. Anything but `success` counts as a change failure |
| `duration_s` | integer | How long the deploy took |

### `incidents` (hypertable, 30-day chunks, segment by `service`)

| Column | Type | Meaning |
|---|---|---|
| `time` | timestamptz | When the incident was opened. Partition column. |
| `service` | text | The affected service |
| `severity` | text | `sev1`, `sev2`, `sev3` |
| `resolved_at` | timestamptz | When it was resolved. `resolved_at - time` is the time to restore |
| `caused_by_deploy` | boolean | Whether a deploy caused it |

### `dora_daily` and `mttr_daily` (continuous aggregates, one row per service per day)

`dora_daily`: `day`, `service`, `deploys`, `failed_deploys`, `lead_time_hours`.
`mttr_daily`: `day`, `service`, `incidents`, `mttr_minutes`.
Both refresh the last 7 days every hour.

### Jobs after Lab 6

| Job | Table | Threshold |
|---|---|---|
| Continuous aggregate refresh | `dora_daily`, `mttr_daily` | every hour, last 7 days |
| Columnstore (compression) | `deployments` | chunks older than 30 days |
| Retention | `deployments`, `incidents` | chunks older than 12 months |

---

## What is in the repo

| Path | Lab | What it is |
|---|---|---|
| `slides/index.html` | 2 | The 23 slides from the video. Open in a browser, arrow keys to move, `?step=N` to jump, `?clean` to hide the controls |
| `.env.example` | 1 | Template for the connection string. Copy to `.env` |
| `sql/00-reset.sql` | | Drops everything so you can start over from Lab 3 |
| `sql/01-schema.sql` | 3 | The `deployments` and `incidents` hypertables |
| `sql/02-generate.sql` | 4 | Six months of events for 30 services, pure SQL, Friday effect included |
| `sql/chunks.sql` | 4 | Why six months became seven chunks |
| `sql/03-dora.sql` | 5 | The two continuous aggregates and their refresh policies |
| `sql/06-read-dora.sql` | 5 | The four DORA numbers for the last seven days |
| `sql/04-policies.sql` | 6 | Compression and retention policies, with before and after sizes |
| `sql/07-read-policies.sql` | 6 | What the policies did. Read-only |
| `sql/05-questions.sql` | 7 | The questions you ask Claude Code, as plain SQL |
| `grafana/setup.py` | 8 | Creates the data source and imports the dashboard into a local Grafana |
| `grafana/dora-dashboard.json` | 8 | The dashboard: four DORA panels plus the per-service table |
| `grafana/queries.sql` | 8 | The panel queries, for building the dashboard by hand |

Run the whole SQL side in one go:

```bash
source .env
for f in 01-schema 02-generate chunks 03-dora 06-read-dora 04-policies 07-read-policies; do
  psql "$TIGER_URL" -f "sql/$f.sql"
done
```

---

## Troubleshooting

**`psql: command not found` on macOS after `brew install libpq`.** Run `brew link --force libpq`, then open a
new terminal.

**`TIGER_URL is not set`.** Run `source .env` in the same shell first. On PowerShell set
`$env:TIGER_URL` instead.

**The password has special characters and the connection fails.** URL-encode it in `.env` (for example `@`
becomes `%40`, `#` becomes `%23`). `grafana/setup.py` decodes it for you.

**`SSL connection is required`.** Keep `?sslmode=require` at the end of the connection string.

**`02-generate.sql` takes a while.** It inserts about 66,000 rows with `random()`; 10 to 30 seconds is normal on
the smallest service.

**Chunk count is not seven.** It depends on where today falls on the 30-day grid. Six to eight is normal. Run
`sql/chunks.sql` to see the boundaries.

**Compression ratio is not 3.9×.** Random data compresses differently each run. Anything from about 3× to 5× is
normal. If the ratio is 1.0 and `chunks_compressed` says `0 of 7`, the chunks were younger than 30 days; wait or
lower the `after` interval.

**Continuous aggregate shows no rows.** The first `refresh_continuous_aggregate` call in `03-dora.sql` fills it.
If you created the views another way, run that call once by hand.

**Grafana: "data source create failed" with 401.** The login is not `admin:admin` any more. Set
`GRAFANA_AUTH=admin:<your password>` in `.env` and re-run the script.

**Grafana connection test fails.** Tiger Cloud needs SSL; the script sets `sslmode=require`. Check the service is
running in the console and that your network allows outbound connections on the service port.

**Claude Code does not see Tiger MCP.** Run `tiger mcp install` again, then restart Claude Code. `tiger db ping`
must succeed first.

**Claude finds the Friday effect too easily.** You started it inside this repo. Start it from an empty folder so
it cannot read `02-generate.sql`.

---

## Start over, or clean up

Wipe the service back to empty and begin again at Lab 3:

```bash
psql "$TIGER_URL" -f sql/00-reset.sql
```

Stop and remove Grafana:

```bash
docker rm -f grafana
```

When you are done with the workshop, **delete the service in the Tiger Cloud console** (or rotate its password)
so the connection string in your `.env` stops working.

---

## FAQ

**Do I need to know TimescaleDB already?** No. It is a Postgres extension. Everything here is standard SQL plus
`time_bucket`, `WITH (timescaledb.continuous)`, and four policy functions. The video explains each one when it
first appears.

**Can I run this on my own Postgres instead of Tiger Cloud?** Yes, if it has the TimescaleDB extension
installed (`CREATE EXTENSION timescaledb;`). Tiger Cloud is used in the video because it comes with the
extension, the Tiger CLI and Tiger MCP ready, and the credit makes it free for the workshop.

**Can I use my real deploy and incident data?** That is the point. Replace `sql/02-generate.sql` with whatever
writes your events into the two tables (a webhook from your CI, a script over your incident tool's API). The
aggregates, policies, dashboard and MCP setup do not change.

**Why slice the tables into chunks at all?** Because time is how you read this data. A query for last
week touches one chunk; compression and retention work on whole chunks; and the newest chunk stays small and hot
in memory. That is the whole idea of the workshop.

**Is this the full video script?** No. The recording scripts, the teleprompter text and the sponsor brief are
not in this repo. The code, the SQL, the dashboard and the slides are.

---

## Links

- The workshop video: https://youtu.be/iTjA_uJ0qR0
- $1,000 Tiger Cloud credit: https://www.tigerdata.com/go/kol
- Tiger Data workshops: https://github.com/timescale/TigerData-Workshops
- More from me: [YouTube @RahulWagh](https://www.youtube.com/@RahulWagh) · [jhooq.com](https://jhooq.com)

This workshop was sponsored by Tiger Data. The architecture, the SQL and the opinions are my own.
