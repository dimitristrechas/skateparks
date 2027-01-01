# Commands

`sh scripts.sh` without arguments opens an interactive menu. Everything below runs without prompts, so it also suits scripts and agents.

## scripts.sh

```bash
# Tests (each run uses a disposable container and prepares the test database)
sh scripts.sh test                            # all except system tests, with coverage
sh scripts.sh test --fast                     # all except system tests, no coverage
sh scripts.sh test test/models/foo_test.rb:42 # one file, folder or line, no coverage
sh scripts.sh test --system [path]            # Capybara system tests in Chromium
sh scripts.sh test-changed [--base main]      # tests mapped from changed files

# Linting and security
sh scripts.sh lint                            # RuboCop, Herb, Prettier
sh scripts.sh lint --full                     # the same plus Zeitwerk
sh scripts.sh lint --fix                      # auto-fix, then check
sh scripts.sh lint-changed [--base main]      # changed files only
sh scripts.sh security                        # Brakeman, bundle-audit, pnpm audit

# Gates
sh scripts.sh gate-quick [--base main]        # lint-changed + test-changed
sh scripts.sh ci                              # lint --full + security

# Development server
sh scripts.sh dev up                          # returns when the app responds; or: down, logs, console, bash, migrate, seed, cache-clear
sh scripts.sh dev rebuild --force             # rebuild the image and recreate the containers
sh scripts.sh dev reset --force               # reset the database; deletes its data

# Test environment
sh scripts.sh test-server up                  # prepare the test database; or: console, bash, schema-load
sh scripts.sh test-server rebuild --force     # rebuild the image first

# Browser check against the dev server (see the browser-smoke skill)
sh scripts.sh browser smoke [--public|--admin] [--mobile] [--screenshots]
sh scripts.sh browser login                   # sign in as the admin from .env
sh scripts.sh browser close
```

## Quality gates

| When                   | Run                                                |
| ---------------------- | -------------------------------------------------- |
| WIP commit             | `sh scripts.sh gate-quick`                         |
| Before push, PR, merge | `sh scripts.sh test --fast` and `sh scripts.sh ci` |

`sh scripts.sh ci` does not run tests. CI also runs the system tests, `actionlint` and `hadolint`.

**How `test-changed` picks tests:**

- Ruby files in `app/{models,controllers,components,helpers,jobs,mailers}/` map to the matching `test/**/*_test.rb`. Changed test files run as they are.
- It runs `test --fast` and `test --system` instead when more than 10 files changed, or when any of these did: migrations, `db/schema.rb`, `Gemfile*`, `test/test_helper.rb`, `test/support/`, `test/factories/`, `config/application.rb`, `config/database.yml`, `config/environments/test.rb`, `Dockerfile.development`, `docker-compose.yml`, `.env.test`.
- Everything else maps to **no tests**. That is fine for views, locales and CSS, but run `test --fast` yourself for `app/workers/`, `lib/` and `config/routes.rb`.

## Direct commands

For what `scripts.sh` does not cover, such as running a test by name or linting one file:

```bash
docker compose run --rm -T --env-from-file .env.test skateparks-web bin/rails test -n test_method_name
bundle exec rubocop -A --force-exclusion path/to/file.rb
pnpm exec herb-lint --fix path/to/file.html.erb
pnpm exec prettier --write path/to/file.md
```

## Searching

Use `git grep` (tracked files) or `rg` (also untracked files). Plain `grep -r .` walks `.pnpm-store/` and `node_modules/` and can hang for minutes.
