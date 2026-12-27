# DevOps Implementation

Based on [inertiajs/demo-v3](https://github.com/inertiajs/demo-v3) (Laravel 13, PHP 8.5, Vue 3).

## Architecture

```mermaid
flowchart LR
  B[Browser] -->|8080| W[web: Nginx] --> A[app: PHP-FPM]
  B -->|8081| R[reverb: WebSockets]
  A --> D[(db: MySQL 8.4)]
  A --> C[(redis: cache, session, queue)]
  C --> Q[worker: queue jobs]
  A --> R
```

## Containers

- Multi-stage `Dockerfile`: `deps`, `wayfinder`, `frontend`, `prod` (PHP-FPM, non-root `www-data`), `web` (Nginx).
- `.dockerignore` keeps `.env`, `vendor`, `node_modules` and tests out of the images.
- `compose.yaml` runs six services. MySQL, Redis and web have health checks. MySQL data is stored in a volume.
- Secrets come from `.env`, which is not committed.

## Run locally

Set these in `.env` (start from `.env.example`): `APP_KEY`, `MYSQL_PASSWORD`, `MYSQL_ROOT_PASSWORD`, `REVERB_APP_ID`, `REVERB_APP_SECRET`.

```bash
docker compose up -d --build
docker compose exec app php artisan migrate --force
```

App: http://localhost:8080

## CI pipeline (GitHub Actions)

| Job | What it does |
|---|---|
| `lint` | Pint (code style), PHPStan (static analysis) |
| `test` | Unit and Feature tests on in-memory SQLite |
| `security` | `composer audit`, `pnpm audit`, Gitleaks |
| `docker` | Builds both images, scans them with Trivy, pushes to GHCR on `main` |
| `ci-gate` | Fails if any job above fails, is cancelled or is skipped |

`main` is protected: a pull request and a passing `ci-gate` are required to merge.

## Deploy and rollback

```bash
bash deploy.sh <commit-sha>
```

The script pulls the images from GHCR, starts them, waits for health checks and runs migrations. If the release is unhealthy, it restores the last good version. Tested with a deliberately broken web image.

This runs on a local machine, as no server was available.

## Problems found and fixed

- Composer audit flagged `spomky-labs/pki-framework` and `nesbot/carbon`; both were updated.
- Trivy flagged BusyBox CVEs in the Alpine images; fixed with `apk upgrade`.
- Login failed because `VITE_REVERB_*` values were missing at build time; added as build arguments.

## Known limitations

- Rollback restores images only, not database migrations.
- CI tests use SQLite, while the app runs on MySQL.
- Browser (Playwright) tests and ESLint are not part of CI.
- `/up` does not check the database or Redis.

## Evidence

_Add screenshots: green pipeline, blocked merge, healthy and unhealthy containers, rollback output._