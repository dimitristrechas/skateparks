# AGENTS.md

Skatepark directory app: Rails 8.1, Ruby (version in `.ruby-version`), PostgreSQL 17, Hotwire, Tailwind 4.

**This file is the canonical source for project instructions.** Tool-specific files (`.cursor/`, `.claude/`, `.codex/`, `opencode.json`) extend it and must not contradict it.

## Rules

- Do not commit unless explicitly instructed.
- Use `sh scripts.sh` for the dev server, tests, linting and formatting. Use `docker compose`, `bundle` or `pnpm` directly only for what it does not cover.
- Tests run only in Docker. Never run `bin/rails test` on the host.
- **WIP commits on a feature branch:** `sh scripts.sh gate-quick` is enough. It has no test mapping for `app/workers/`, `lib/` or `config/routes.rb`; run `sh scripts.sh test --fast` when you change those.
- **Before push, PR or merge to `main`:** run `sh scripts.sh test --fast` and `sh scripts.sh ci` once. `lint` and the pre-commit hooks are not enough: they skip `pnpm audit`, which CI runs.
- **Commit messages:** [Conventional Commits](https://www.conventionalcommits.org/), always with a type prefix (`feat:`, `fix(SK8-123):`, `chore(agents):`). See [conventions](.agent-docs/conventions.md#commit-messages).

## Product quality

- **Copy:** No hardcoded user-facing strings in views, components, mailers or flash. Use `I18n.t` with keys in **both** `en.yml` and `el.yml` for interface text, and Mobility attributes for per-record content. Query translated columns through `Model.i18n` ([details](.agent-docs/conventions.md#translations)).
- **Accessibility:** Semantic HTML first, accessible names on controls, keyboard support (Tab, Enter, Escape, arrows where applicable) without traps, visible focus, sufficient contrast. Decorative SVGs get `aria-hidden="true"`.
- **Responsive:** Mobile-first. Keep touch targets at the existing `min-h-8` / `min-w-8` or larger.
- **Queries:** Eager-load every association that an index, show or admin list touches. After changing controllers or associations, check query counts ([how](docs/minitest-implementation.md#query-count-guards)).
- **Visual consistency:** Reuse ViewComponents (`ButtonComponent`, `IconButtonComponent`, …) and the patterns in `app/assets/tailwind/application.css` before writing ad hoc Tailwind. Match their focus rings and spacing.
- **Browser check:** After UI, view, route, controller or locale changes, run `sh scripts.sh browser smoke` before opening a PR (see the `browser-smoke` skill). Never read or echo the admin credentials in `.env`.

## Project tracking

- **Issues:** Linear, team `SK8`, via the `linear` MCP server. Always write full identifiers (`SK8-<n>`) and use them as the commit scope.
- **Triage labels:** `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`.
- **Domain docs:** record terms in `GLOSSARY.md` and decisions in `docs/adr/`, both at the repo root. Create them when first needed.

## Reference

| Topic                                           | Document                                                                     |
| ----------------------------------------------- | ---------------------------------------------------------------------------- |
| First-time setup                                | [README.md](README.md)                                                       |
| Commands and quality gates                      | [.agent-docs/commands.md](.agent-docs/commands.md)                           |
| Code and commit conventions                     | [.agent-docs/conventions.md](.agent-docs/conventions.md)                     |
| Environment, CI/CD, production, troubleshooting | [.agent-docs/operations.md](.agent-docs/operations.md)                       |
| Agents, skills and MCP servers across AI tools  | [.agent-docs/ai-tooling.md](.agent-docs/ai-tooling.md)                       |
| Writing tests                                   | [docs/minitest-implementation.md](docs/minitest-implementation.md)           |
| Authentication and authorization                | [docs/authentication-authorization.md](docs/authentication-authorization.md) |
| SEO metadata, structured data, sitemap          | [docs/seo-guide.md](docs/seo-guide.md)                                       |
| Homepage announcements                          | [docs/site-announcements.md](docs/site-announcements.md)                     |
| Visitor video suggestions                       | [docs/video-suggestions.md](docs/video-suggestions.md)                       |
