# Postgres for DevOps Engineers: a DORA metrics platform on Tiger Cloud

Companion repository for the workshop video. You build a small but real DevOps metrics platform:
deployment and incident events land in Tiger Cloud (Postgres with TimescaleDB), the database computes
the four DORA metrics by itself, compression and retention policies keep it small, Claude Code answers
questions about the data through Tiger MCP, and Grafana shows the dashboard.

**Start here:** sign up for Tiger Cloud with this link to get the $1,000 credit, 30 days, no credit card:
**https://www.tigerdata.com/go/kol**. Every lab below runs on that service.

## What is in here

| Path | What it is |
|---|---|
| `slides/index.html` | The 23 slides from the video. Open in a browser, use the arrow keys, or `?step=N`. |
| `sql/00-reset.sql` | Wipes the service so you can start over |
| `sql/01-schema.sql` | Lab 3: the `deployments` and `incidents` hypertables |
| `sql/02-generate.sql` | Lab 4: six months of events for 30 services, pure SQL |
| `sql/chunks.sql` | Lab 4: why six months became seven chunks |
| `sql/03-dora.sql` | Lab 5: the two continuous aggregates, `dora_daily` and `mttr_daily` |
| `sql/06-read-dora.sql` | Lab 5: read one week of results |
| `sql/04-policies.sql` | Lab 6: compression and retention policies |
| `sql/07-read-policies.sql` | Lab 6: what the policies did |
| `sql/05-questions.sql` | The questions you will ask Claude Code in Lab 7, as plain SQL |
| `grafana/setup.py` | Lab 8: creates the Tiger Cloud data source and imports the dashboard |
| `grafana/dora-dashboard.json` | Lab 8: the dashboard, four DORA panels plus a table |
| `grafana/queries.sql` | Lab 8: the panel queries |

## Run it yourself

1. Install `psql`, the Postgres client only. macOS: `brew install libpq && brew link --force libpq`.
   Windows: `winget install --id PostgreSQL.PostgreSQL.17 -e`, then add `C:\Program Files\PostgreSQL\17\bin` to your PATH.
   Debian or Ubuntu: `sudo apt install -y postgresql-client`. Fedora: `sudo dnf install -y postgresql`.
2. Create a service in the Tiger Cloud console and copy its connection string.
3. `cp .env.example .env`, paste the connection string into `.env`, then `source .env`
   (PowerShell: `$env:TIGER_URL = "postgres://..."`). Never commit `.env`; the password is in it.
4. Run the labs in order:

```bash
psql "$TIGER_URL" -c "SELECT version();"
psql "$TIGER_URL" -f sql/01-schema.sql
psql "$TIGER_URL" -f sql/02-generate.sql
psql "$TIGER_URL" -f sql/chunks.sql
psql "$TIGER_URL" -f sql/03-dora.sql
psql "$TIGER_URL" -f sql/06-read-dora.sql
psql "$TIGER_URL" -f sql/04-policies.sql
psql "$TIGER_URL" -f sql/07-read-policies.sql
```

5. Claude Code through Tiger MCP (Lab 7). Start Claude from an empty folder so it finds the Friday effect in the data, not in `sql/02-generate.sql`:

```bash
curl -fsSL https://cli.tigerdata.com | sh
tiger auth login
tiger mcp install
tiger db save-password <your-service-name>
tiger db ping <your-service-name>
mkdir -p ~/tiger-demo && cd ~/tiger-demo && claude --permission-mode default
```

6. Grafana (Lab 8), with Docker running:

```bash
docker run -d --name grafana -p 3000:3000 grafana/grafana
source .env && python3 grafana/setup.py
open http://localhost:3000/d/dora-metrics
```

Sign in with `admin` / `admin` and skip the password change.

Your numbers will differ a little from the video, because the generator uses `random()`. The shape will not:
about 360 deployments a day, about a day of lead time, about two hours to restore, and Friday deployments
failing roughly 2.5 to 3 times as often as Monday ones.

## More

- Tiger Data workshops: https://github.com/timescale/TigerData-Workshops
- The video and the full write-up on jhooq.com are linked from the channel once they are live.

This workshop was sponsored by Tiger Data. The architecture, the SQL and the opinions are my own.
