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
- A `2xx` target with an empty body fails.
- Optional third column:
  - `json` requires the body to parse as JSON.
  - `has:<text>` requires the body to contain `<text>` (rest of the line).

`has:` exists for `app.civictech.guide`, which is the Softr-hosted app rather
than the directory API. Softr answers `200` on any path and serves its own
"Page not found" page, so the status code carries no information there: the root
returns `<title>Explore the Civic Tech Field Guide</title>` and an unknown path
returns `<title>Page not found</title>`, both with a `200`. The page title is
the only thing worth asserting.

Failures turn the run red, which sends the usual GitHub notification. Each
target gets one retry three seconds later, so a single blip does not alert.

## Running it locally

```sh
./check.sh targets.txt
```

## Which host is which

- `civictech.guide` is production for the directory API. It is the host named in
  `servers[]` of the live spec.
- `directory.civictech.guide` `301`s to `civictech.guide`. The redirect itself is
  asserted so a silent change of target fails.
- `app.civictech.guide` is the Softr-hosted app, a separate product surface.
- `staging-directory.civictech.guide` is no longer checked. It served the same app as
  the apex during the migration and is being retired; every target it covered has an
  apex equivalent above, so dropping it loses no coverage.

## Known gap

`/api/mcp` answers as `text/event-stream` and holds the connection open, so a
plain curl probe can only time out. It needs a protocol-aware client. The
per-repo smoke suites still cover it on `workflow_dispatch`.
