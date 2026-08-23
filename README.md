# ctfg-uptime

Checks that the public Civic Tech Field Guide endpoints are up, on a 6-hourly
schedule. One workflow, one job, one target list.

## Why this repo exists

`ctfg-website` and `ctfg-website-homepage` each carried a byte-identical `API
smoke` workflow on a `0 */6 * * *` cron. Every Actions job is billed rounded up
to a whole minute even when it finishes in 20 seconds, so the pair cost 246
billed minutes a month out of the org's 2,000. Both also fell back to the same
default URL, because neither repo ever set the `SMOKE_URL` variable the
workflow comment told them to set, so both were checking staging and nothing
was checking production.

Consolidating into one job halves the bill and puts the target list somewhere a
person can read it.

## Adding a target

Edit `targets.txt`. One line per target:

```
<expected-status>  <url>  [json]
```

- The status is asserted exactly. Redirects are **not** followed, so
  `301 https://directory.civictech.guide/` fails if that host ever starts
  answering something else.
- A `2xx` target with an empty body fails. `app.civictech.guide` answers `200`
  with HTML for every path, including `/api/v1`, so "responds" is not "works".
- The optional third column `json` additionally requires the body to parse as
  JSON.

Failures turn the run red, which sends the usual GitHub notification. Each
target gets one retry three seconds later, so a single blip does not alert.

## Running it locally

```sh
./check.sh targets.txt
```

## Known gap

`/api/mcp` answers as `text/event-stream` and holds the connection open, so a
plain curl probe can only time out. It needs a protocol-aware client. The
per-repo smoke suites still cover it on `workflow_dispatch`.
