# Operations

**Local:** [Docker](#docker) · [Versions](#pinned-versions) · [Secrets](#environment-files-and-credentials) · [Git hooks](#git-hooks) · [Troubleshooting](#troubleshooting)
**Delivery:** [CI/CD](#cicd) · [Renovate](#renovate)
**Production:** [Roll back](#roll-back-a-deploy) · [Restore the database](#restore-the-database-from-a-backup) · [Email](#email) · [Client IP](#client-ip-behind-cloudflare) · [Firewall](#firewall) · [Server errors](#server-errors-in-posthog) · [Request logs](#match-request-logs-to-posthog-sessions)

## Docker

One compose stack, `docker-compose.yml`. Container names match service names.

| Service             | Purpose                                                                | Host port |
| ------------------- | ---------------------------------------------------------------------- | --------- |
| `skateparks-web`    | Development server (`foreman`: web, Tailwind watch, Sidekiq)           | 3002      |
| `skateparks-db`     | PostgreSQL with `skateparks_development` and `skateparks_test`         | 5434      |
| `skateparks-redis`  | Redis, logical DB `/1` for development and `/2` for test               | 6379      |
| `skateparks-chrome` | Chromium for system tests (profile `test`, started by `test --system`) | none      |

- Tests have no long-running service. Each run starts a disposable container from the `skateparks-dev` image with `RAILS_ENV=test` and `.env.test`.
- The code is volume-mounted, so changes apply without a rebuild. Gems with native extensions need `sh scripts.sh dev rebuild --force`.
- `sh scripts.sh dev up` waits until `/healthcheck` responds. If the app crashes, it stops at once and prints the logs and any missing gems.
- `Dockerfile` is the production image (multi-stage, non-root). `Dockerfile.development` serves development and tests.

## Pinned versions

- **PostgreSQL:** `docker-compose.yml` and CI use the exact tag that runs in production. For a minor update, set the same tag in Dokploy and redeploy it before merging the Renovate PR. Renovate never proposes a major: that needs a new Dokploy service with dump and restore, never a tag bump on the live data directory.
- **Node:** pinned in `.nvmrc`. `scripts.sh` puts that version on `PATH` even in non-interactive shells, and `pnpm install` fails on older majors.
- **Ruby:** pinned in `.ruby-version`.

`test/lib/version_sync_test.rb` checks that the Dockerfiles match the Node and Ruby pins, and that the Gemfile matches the Ruby one.

## Environment files and credentials

Never commit `.env`, `.env.test` or `config/credentials/*.key`. The [README](../README.md#set-up-the-development-environment) explains how to create them.

Edit production secrets (needs `config/credentials/production.key`):

```bash
VISUAL="code --wait" bin/rails credentials:edit --environment production
```

## Git hooks

Lefthook (`lefthook.yml`) runs these on changed files:

- **pre-commit:** auto-fixes with Prettier, Herb and RuboCop, then re-checks Herb and RuboCop. A failure blocks the commit.
- **pre-push:** Brakeman, bundle-audit and `pnpm audit`, on the whole project.

## Troubleshooting

| Problem                            | Try                                                                       |
| ---------------------------------- | ------------------------------------------------------------------------- |
| Container won't start              | `docker compose logs skateparks-web`                                      |
| Database connection refused        | `docker compose ps`: `skateparks-db` must be healthy                      |
| Tests fail with database errors    | `sh scripts.sh test-server schema-load`                                   |
| A new gem is not picked up         | `sh scripts.sh dev rebuild --force`                                       |
| Permission errors on the volume    | Check `CODEBASE_VOLUME` in `.env`                                         |
| `scripts.sh` fails on WSL          | CRLF line endings: `sudo apt-get install dos2unix && dos2unix scripts.sh` |
| MCP server missing from an AI tool | See [MCP tokens](ai-tooling.md#tokens)                                    |

## CI/CD

`.github/workflows/ci-cd.yml` runs on PRs and on pushes to `main`:

| Job                | Runs                                                                              |
| ------------------ | --------------------------------------------------------------------------------- |
| `workflow-lint`    | actionlint, hadolint                                                              |
| `test`             | Tests, then system tests. New directories under `test/` must be added to its list |
| `rubocop-brakeman` | Zeitwerk, RuboCop, Brakeman, bundle-audit                                         |
| `herb-prettier`    | Prettier, Herb lint and format, `pnpm audit --audit-level moderate`               |
| `docker-validate`  | PRs only: builds the `linux/arm64` production image                               |
| `docker-publish`   | `main` only: publishes the image to GHCR as `:latest` and `:sha-<short>`          |
| `deploy`           | `main` only: triggers the Dokploy webhook                                         |

The first four must pass before the image jobs run. Changes to only `docs/` or Markdown files skip this workflow; `markdown.yml` checks Markdown with Prettier.

`audit.yml` runs bundle-audit and `pnpm audit` against `main` daily, so new advisories show up before they block a PR.

## Renovate

`.github/workflows/renovate.yml` runs self-hosted Renovate daily at 00:17 UTC. It calls the shared workflow in `renovate-config`, which holds the Renovate version. Shared settings (schedule, release-age holds, major grouping) come from [`dimitristrechas/renovate-config`](https://github.com/dimitristrechas/renovate-config), repo-specific package rules are in `renovate.json`, runner settings in `.github/renovate-config.json5`.

- **PRs:** one automerged weekly PR for non-major updates, and separate PRs for majors by ecosystem, Ruby minors and majors (30-day hold, manual merge), PostgreSQL and formatters.
- **Schedule:** non-major updates (including Ruby, PostgreSQL and formatters) and lock file maintenance run on Mondays, majors on any day. Security fixes ignore the schedule. GitHub can delay scheduled runs by hours, so avoid narrow windows in `renovate.json`: `schedule:weekly` (Monday before 4am) never matched.
- **Transitive dependencies:** only Monday's lock file maintenance updates them. OSV alerts do not cover them.
- **Troubleshooting:** the workflow stays green when a branch fails. Check "Errored" in the Dependency Dashboard issue, then run the workflow manually with `logLevel=debug`, `dryRun` and `ignoreSchedule`. The dashboard can also force pending branches.

**One-time GitHub setup:**

1. Create a private [GitHub App](https://github.com/settings/apps/new) with the webhook disabled, and install it on this repository only. It authors Renovate's commits and PRs. Permissions: read for Administration and Dependabot alerts; read and write for Checks, Commit statuses, Contents, Issues, Pull requests and Workflows.
2. Under Settings → Secrets and variables → Actions, add the variable `RENOVATE_APP_CLIENT_ID` and the secret `RENOVATE_APP_PRIVATE_KEY` (contents of a generated `.pem` key).
3. Under Settings → Actions → General, enable **Allow GitHub Actions to create and approve pull requests**.
4. Run the workflow manually once to verify.

## Production

The app runs on Dokploy as application `web`, behind Cloudflare and Traefik. Merging to `main` deploys it. Never run `docker compose down -v` there: it destroys the named volumes.

### Roll back a deploy

The manual **Rollback production** workflow (`rollback.yml`) points `:latest` at an older image, reverses the migrations added since, redeploys and waits for the healthcheck.

1. Choose the target commit from `git log --oneline -15` or Dokploy → `web` → Deployments. GHCR keeps about 10 recent images, so you cannot go back further.
2. GitHub → Actions → **Rollback production** → **Run workflow**, on branch `main`:
   - **Target commit SHA:** empty means the previous successful deployment.
   - **Skip migration reversal:** leave unchecked unless there were no migrations or you already reversed them.
3. Check that the run is green, <https://www.skateparks.gr/healthcheck> returns 200, and Dokploy shows `Rollback to <sha> via rollback.yml`.

`main` still contains the bad commit, so the next merge deploys it again. Follow up with `git revert`. Reverting a migration commit deletes the file but leaves the schema change, so reverse the migration first (this workflow does) or write a new one that undoes it.

The workflow needs the repository secrets `DOKPLOY_API_KEY` and `DOKPLOY_WEBHOOK_KEY`. It reverses migrations inside the running container through a Dokploy schedule, `ops-rollback-migrations`, which it creates on first use.

### Restore the database from a backup

Dokploy dumps the `skateparks` database to Cloudflare R2 daily at midnight UTC (destination `R2-skateparks`, bucket `skateparks`, prefix `postgres/`). You can only restore to one of those dumps, and **everything written after it is lost**.

1. Dokploy → Postgres service `postgres` → Backups: check that the dump you want is marked `done`.
2. Stop app traffic if possible.
3. If the bad deploy included migrations, first [roll back](#roll-back-a-deploy) so the running image matches the restored schema.
4. Restore the dump from the Dokploy dashboard, or download it from R2 and use `pg_restore`.
5. Redeploy if needed, then check <https://www.skateparks.gr/healthcheck> and spot-check the data.

### Email

Production sends mail through Resend over SMTP as `noreply@skateparks.gr`. Sidekiq delivers it and retries failures, so check `/admin/sidekiq` when an email does not arrive.

- **Port:** 587 with STARTTLS. Hetzner [blocks outbound 25 and 465](https://docs.hetzner.com/cloud/servers/faq/) by default, which shows up as `Net::OpenTimeout`.
- **Rails credentials:** `resend.api_key`, a Resend key with sending access only.
- **Cloudflare DNS:** the records Resend lists for `skateparks.gr`: a DKIM TXT on `resend._domainkey` and DNS-only CNAMEs on `send` and `rsend`. None are on the root domain, so Email Routing is unaffected.

### Client IP behind Cloudflare

`lib/middleware/cloudflare_client_ip.rb` sets `request.remote_ip` from `CF-Connecting-IP`, but only when the request carries a secret that our Cloudflare zone adds. The same value must be in both places:

- **Rails credentials:** `cloudflare.origin_secret`.
- **Cloudflare:** a request header transform rule on `skateparks.gr`, for all incoming requests, that sets the static header `X-Origin-Auth`.

If the values differ or one is missing, including while you change the secret, the site still works, but visitors share per-IP rate limits because `request.remote_ip` is a Cloudflare address.

### Firewall

Ports 80 and 443 accept traffic only from Cloudflare, so every domain on the server must be proxied by Cloudflare.

The `Cloudflare IP ranges` workflow compares `.github/cloudflare-ips.txt` with Cloudflare's list every Monday and fails if they differ. When it does:

1. Update the sources of **both** the port 80 and port 443 rules in the hosting provider's console. Add new ranges promptly: visitors arriving through a missing range get Cloudflare 522 errors.
2. Update `.github/cloudflare-ips.txt` to match, sorted with `LC_ALL=C sort`.

### Server errors in PostHog

Production reports unhandled request errors and every failed Sidekiq attempt (emails included) to PostHog → Error tracking. It uses the `POSTHOG_API_KEY` of the `web` application, whose container also runs Sidekiq.

Errors are sent for every visitor, so `lib/posthog_error_filter.rb` keeps an allowlist of properties and redacts emails and tokens from messages. Update the privacy page before allowing anything that identifies a visitor. If the visitor accepted analytics, the error links to their session replay.

### Match request logs to PostHog sessions

Production request logs carry a `posthog_session=<id>` tag when the visitor accepted analytics. Copy the session ID from PostHog and search for it in Dokploy → `web` → Logs.

The first request of a new session has no tag, because PostHog creates the session after that page loads. For those, compare the time to first byte with the response's `Server-Timing: app;dur=<ms>` header: the difference is network, Cloudflare, Traefik or Puma queueing.
