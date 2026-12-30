# E8: free private deploy and Android app

## Why

The app only works while the user's laptop is running Docker. The user wants it on their phone, at
any time, for free, with nobody else able to use it. There is one user and very little load: 86
receipts, 405 products, about 3 new receipts a month, a database dump of 0.5 MB.

The user may lose access to the current Mac in a few months and keep only a Windows 11 PC, so
nothing in production can depend on a particular computer.

## Goals

- The API and the database run in the cloud at no cost.
- Nobody but the user, their app and the scheduled jobs can use the API or see Swagger.
- New receipts in Drive show up in the app without the user doing anything.
- The user is told when a scheduled job fails or does not run.
- The app is installed on the user's Android phone from an APK they build themselves.
- The APK can be built and updated from the Mac or from Windows 11.

Non-goals:

- Publishing the app in Play Store, GitHub Releases or anywhere else.
- Hosting the web version. It stays as the way to develop.
- User accounts, sign-in screens or more than one user.
- An iOS build, or building the APK in CI.
- Celery, Redis or any other queue (see Approaches).

Anti-goals: a bill, a public endpoint that spends the Gemini quota, or losing data in the move.

## Constraints

- The repository is public. No secret, real purchase, project URL or APK is committed or attached to
  a CI run.
- The database is real and irreplaceable. No Docker volume is ever deleted, and the local database is
  only read during the move.
- Docker is started only after asking the user, and stopped when done.
- Alembic at startup stays the way the schema is updated.
- User-facing text in Spanish, everything else in English. The deploy guide is for the user, so it is
  in Spanish, like `frontend/README.md`.

Limits of the free plans, read on 2026-12-30:

| Limit | Value | What it means here |
|---|---|---|
| Vercel Hobby, function duration | 300 s | The sync must be split |
| Vercel Hobby, request body | 4.5 MB | Limits `/tickets/upload`; current receipts are far smaller |
| Vercel Hobby, cron | once a day, at any point of the UTC hour | Two daily jobs, hours apart |
| Vercel Hobby, runtime logs | 1 hour | Logs are no use for finding out later why a job failed |
| Healthchecks.io Hobbyist | 20 jobs | Two are needed |
| Neon Free, storage | 1 GB | Far more than needed |
| Neon Free, compute | 100 CU-hours a month, sleeps after 5 min idle | Anonymous requests should not keep it awake |
| Neon Free, restore | 6 hours back | Manual backups are still needed |

## Approaches

Where the API runs:

- **A. Vercel + Neon (chosen by the user).** Wakes up in seconds (estimate, to be measured), and has
  daily cron jobs with private access. In exchange, no request can last more than 5 minutes and there
  is no disk for the Drive credentials.
- **B. Render + Neon.** Uses the current Dockerfile almost unchanged, but takes about a minute to wake
  up, and this app is nearly always asleep when opened.

Neon was preferred to Supabase, which pauses a free project after a week without use, and to Render's
free Postgres, which expires after 30 days.

How the sync fits in 5 minutes:

- **A. Two daily jobs (chosen by the user).** One saves the new receipts, the other looks up pending
  products in Open Food Facts (OFF). The database already records what is pending, so it is the queue.
  Pictures and categories arrive hours after the receipt.
- **B. Celery on Vercel Queues.** Pictures within minutes and immediate retries, but each task has a
  duration limit too, so the work must be split anyway, and it is one more thing to run and test for 3
  receipts a month.

Where the APK is built:

- **A. The user's computer (chosen by the user).** The API key can go inside the APK, so there is no
  setup screen. It needs the Android tools installed once per computer.
- **B. GitHub Actions.** Nothing to install, but the repository is public and so are its artifacts, so
  the app would have to ask for the key.

## Overview

```text
Phone (APK) ----- X-API-Key ------> Vercel, Frankfurt        Neon, Frankfurt
Browser --------- Basic auth -----> /swagger          -----> Postgres 16
Vercel cron ----- Bearer secret --> /api/v1/cron/*
                                      |-- Google Drive (read only)
                                      |-- Gemini
                                      |-- Open Food Facts
                                      '-- Healthchecks.io ---> alert to the user
```

Merging to `main` deploys to production. CI runs on every pull request, as today.

## Access

Nothing is public in production. Today `/health`, `/swagger`, `/openapi.json` and `/redoc` are.

| Path | Accepts |
|---|---|
| `/swagger`, `/openapi.json` | HTTP Basic with `DOCS_USERNAME` and `DOCS_PASSWORD` |
| `/api/v1/cron/*` | `Authorization: Bearer <CRON_SECRET>`, or the API key |
| Everything else, `/health` included | `X-API-Key` |
| `/redoc` | Removed: it duplicates Swagger |

- A missing or wrong Basic login returns 401 with `WWW-Authenticate: Basic`, so the browser asks for
  it. Requests made from Swagger still need the API key, through its existing Authorize button.
- The docs password is not the API key: the key travels inside the APK, and the two can be changed
  separately.
- The cron secret works only on the cron paths.
- `/health` stops being public because it queries the database, so anyone could keep Neon awake.
- An anonymous request can still wake Neon if it makes Vercel start a new instance, because the
  migrations run at startup. This is accepted: each time costs about 5 minutes of the 400 hours a month
  the free plan gives, and moving the migrations elsewhere would break a rule of the project.
- `OPTIONS` requests still pass, for CORS in development.
- All secrets are compared in constant time, as `api_key_matches` does now.
- With `DEBUG=false` the API refuses to start if `API_KEY`, `DOCS_PASSWORD` or `CRON_SECRET` is empty.
  With `DEBUG=true` an empty value leaves its paths open, as the API key does today.
- Vercel must leave the production domain reachable, or the app could not call it. Every other
  deployment URL stays behind Vercel's own login.

## Backend changes

**Splitting the sync.** `process_extracted_receipt` no longer looks products up in OFF. It saves the
receipt and leaves the new products pending (`off_synced_at` null), as they already are when a lookup
fails. This applies to the Drive sync and to `/tickets/upload`, locally too. `products_enriched` leaves
the upload response, and `supermarket_hint` leaves `enrich_products`, because nothing uses them any more.
Pending products are looked up by the second job or by the existing `POST /products/enrich`.

**Cron endpoints.** Vercel calls its cron jobs with `GET`, and the current endpoints are `POST`. A new
router adds two `GET` endpoints that call the same services and are hidden from Swagger:

| Endpoint | Schedule (UTC) | Does |
|---|---|---|
| `/api/v1/cron/sync` | `0 4 * * *` | `sync_drive_folder` |
| `/api/v1/cron/enrich` | `0 6 * * *` | `enrich_pending`, 10 products |

Vercel does not retry a failed job and may run one twice. Both are safe: whatever failed is still
pending the next day, and a receipt inserted twice is already resolved as a duplicate.

**Time limit.** In production `GEMINI_BATCH_LIMIT=2`: each file takes at most two 60 s calls to Gemini,
so two files stay under 300 s. The rest wait for the next day. Ten products take about 200 s at the
usual pace. If OFF is so slow that the job is cut, nothing is saved and it is tried again the next day.

**Something that always fails.** Files are taken oldest first and failed ones are not recorded, so two
files that Gemini can never read would take both places every day and block the newer ones. This is
accepted without new code: all 86 receipts so far were read, and no product is pending. If it happens, a
sync from Swagger names the files, and moving them out of the Drive folder clears the way. For
products, `POST /products/enrich` with a lower `limit` does the same job in smaller batches. The guide
explains both.

**Alerts.** Each cron endpoint reports to its own Healthchecks.io check when it ends. Healthchecks.io
alerts the user on a failure signal, and also when no signal arrives in time, which covers a job that
Vercel cut or never started. The API could not report those by itself.

| Job | Success | Failure signal |
|---|---|---|
| Sync | No file ended in error | Any file in error, an invalid PDF included, or an exception |
| Enrich | The job ended | An exception. Products that failed are not a failure: OFF fails now and then, and they are retried |

- The addresses are two optional variables, `HEALTHCHECK_SYNC_URL` and `HEALTHCHECK_ENRICH_URL`. If one
  is empty, nothing is sent for that job. Both are kept as secrets.
- A signal carries only the number of errors and their codes, never names of files, products or amounts.
- If Healthchecks.io does not answer in a few seconds the job goes on: it never fails because of an alert.
- Only the cron endpoints send signals. A sync run from Swagger already shows its result.
- Each check expects one signal a day, with 3 hours of margin: Vercel may run a job at any point of the
  hour.

**Drive credentials.** A new `GOOGLE_DRIVE_CREDENTIALS_JSON` holds the content of the service account
file. If it is set it wins over `GOOGLE_DRIVE_CREDENTIALS_PATH`, which stays for local use. The three
places that check whether Drive is configured share one check.

**Database connection.** One URL, Neon's direct one (without `-pooler`), for the app and for Alembic. The
direct connection allows about 105 connections, plenty for one user, and avoids the known trouble
between asyncpg's prepared statements and PgBouncer. The engine uses `pool_pre_ping=True`, because Neon
closes connections when it sleeps. Neon's string has to be adapted for asyncpg: the scheme is
`postgresql+asyncpg://`, and `sslmode` and `channel_binding` are replaced by `ssl=require`.

**Vercel configuration.** The project's root directory is `backend/`. The configuration sets the
entrypoint `app.main:app`, region `fra1`, a maximum duration of 300 s, the two cron jobs, and deploys
from `main` only. Preview deployments are turned off: one with the production variables would run
unmerged migrations on the real data. Variables are set for the Production environment only, as a second
barrier. `alembic.ini` and `alembic/versions/` must be in the deployed bundle.

The Dockerfile and docker compose stay for development.

## Production variables

| Variable | Value |
|---|---|
| `DATABASE_URL` | Neon's direct URL, adapted for asyncpg |
| `DEBUG` | `false` |
| `API_KEY`, `DOCS_PASSWORD`, `CRON_SECRET` | Three different random values; letters and numbers only |
| `DOCS_USERNAME` | Chosen by the user |
| `GEMINI_API_KEY`, `GEMINI_MODEL`, `GOOGLE_DRIVE_FOLDER_ID` | Same as in the local `.env` |
| `GOOGLE_DRIVE_CREDENTIALS_JSON` | Content of the service account file |
| `GEMINI_BATCH_LIMIT` | `2` |
| `HEALTHCHECK_SYNC_URL`, `HEALTHCHECK_ENRICH_URL` | The address of each check |

The user creates the Neon, Vercel and Healthchecks.io accounts and enters the secrets themselves. They never go through
the chat, the repository or a command's output.

## Moving the data

1. Create the Neon project: Postgres 16, Frankfurt (`aws-eu-central-1`). The region cannot be changed.
2. With the user's permission, start the local database and make a fresh backup in `backups/`. The
   latest one was made before migration 0007.
3. Restore it into the empty Neon database without owners or privileges, using the Postgres 16 tools from
   the Docker image. This happens before the first deploy, or the migrations would create the tables first.
4. Compare the row count of every table and the Alembic version on both sides. If anything differs, stop.
5. Deploy, and stop the local containers.

From then on Neon is the real database, and the local one is a copy for development, left untouched. A
sync run locally saves to the local copy only.

**Backups.** The guide has one command that dumps Neon into `backups/YYYYMMDD_NN.sql`. It is run by hand
once a month and before merging any migration. The rule in `CLAUDE.md` about never destroying data is
extended to Neon.

## Android app

- The `android/` project is added to `frontend/`, with id `com.albluqmun.grocery_receipt` and the name and
  icon the web version has. The id cannot change later without reinstalling.
- The manifest asks for internet access and nothing else. The app calls the API over HTTPS only.
- The network timeouts go up to 15 s to connect and 30 s to receive, because the first request after a
  while has to wake Vercel and Neon. They are 5 s and 10 s now. Nothing else changes on the screens.
- The API URL and key are read at build time from a JSON file that git ignores, with a committed example
  next to it. The key can be extracted from the APK, which is acceptable because the APK never leaves
  the user's devices. If the phone is lost, the key is changed in Vercel and the APK rebuilt.
- Release builds are signed with the user's own key, never the debug key, which is different on each
  computer. If the signing file is missing the build fails. The key and its password are ignored by git.
- It is one APK for every processor type, larger but with no wrong file to choose. The build number in
  `pubspec.yaml` goes up with each version installed.
- The Android tools are installed without Android Studio. The user accepts Google's licences themselves.
- The APK is installed over USB with `adb`, which comes with those tools. Opening the file on the phone
  also works today, but Google will extend its developer verification to the whole world in 2027. From
  then on, an unregistered app can only be installed or updated with `adb`, or by opening the file after
  a one-time setup on the phone with a one-day wait. `adb` needs no registration
  (<https://developer.android.com/developer-verification/guides/faq>).

## Guide

`docs/deploy.md`, in Spanish, covers: the initial setup of Neon, Vercel and Healthchecks.io, the variables, changing a
secret, making and restoring a backup, installing the tools on Mac and on Windows 11, building the APK,
and installing or updating it on the phone.

It also lists what is not in GitHub and must be kept somewhere private before leaving a computer: the
signing key and its password, the app's JSON file, `.env`, `credentials/` and `backups/`.

## Testing

Integration tests with the real test database, as usual:

- Access: each row of the access table with the right secret, a wrong one and none; the cron secret
  rejected outside the cron paths; `/redoc` gone; startup refused for each missing secret.
- Saving a receipt leaves its new products pending and never calls OFF, from Drive and from upload.
- Both cron endpoints do their work, and answer 503 when Drive or Gemini is not configured.
- Alerts: success, a file in error, an exception, no address set, and Healthchecks.io down. The signal
  contains no file name.
- Drive credentials from JSON, from a file, and JSON winning when both are set.

`test_swagger_docs_are_public`, `test_health_is_public` and the tests that expect products to be looked up
while saving a receipt change, because the behaviour does.

Checks on the real thing, before calling the epic done:

- Without credentials, `/health`, `/swagger`, `/openapi.json`, `/api/v1/products` and both cron paths
  return 401.
- Both jobs, run once by hand from Vercel, finish without errors, and both signals arrive.
- A failure signal sent by hand makes the alert reach the user, by a channel the free plan includes.
- The time of the first request after 10 idle minutes is measured. If it is over 15 s, it is discussed with
  the user before going on.
- On the phone: search, product, chart, receipts, "Ver PDF" and the back button, using mobile data with
  the Mac turned off.
- A second APK with a higher build number installs over the first one with `adb`.

## Order of work

1. Backend changes, with their tests and the Vercel configuration.
2. The Neon project, the data and its check.
3. The Healthchecks.io checks, then merge, then the Vercel project and its variables, then the checks
   without credentials. The merge goes first: importing the project deploys `main` at once, and the old
   `main` leaves Swagger public.
4. The Android project, the tools, the signing key and the APK.
5. The guide, written along the way, and `CLAUDE.md`.

Steps 1 to 3 and 4 to 5 can be two pull requests. The API is useful, and can be tested, before the APK.

## To verify while building

These come from documentation that did not settle them. Each has a way out:

- Whether Vercel's bundle includes `alembic.ini`. If not, the Alembic configuration is built in code.
- Whether the free plan lets the region be `fra1`. If not, the default region works, only slower.
- Whether Vercel's setting for deploying only from `main` works on the free plan. If not, the
  Production-only variables already make any other deployment refuse to start.
- Whether creating the Vercel account asks for a card. If it does, the user decides.

## Left to the builder

Names of functions and test files, how the middleware is organised, the exact Gradle and Vercel files,
and how the icon is generated from the existing images.
