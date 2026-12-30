# skateparks.gr

Bilingual (English and Greek) skatepark directory, built with Rails, PostgreSQL, Hotwire and Tailwind.

## Set up the development environment

You need Docker, [nvm](https://github.com/nvm-sh/nvm), [Lefthook](https://lefthook.dev) and the Ruby version in `.ruby-version`.

1. Clone the repository:

   ```bash
   git clone https://github.com/dimitristrechas/skateparks.git
   cd skateparks
   ```

2. Get `development.key`, `test.key` and `production.key` from a team member and put them in `config/credentials/`.
3. Create the environment files:

   ```bash
   cp .env.example .env
   cp .env.test.example .env.test
   ```

   Fill in the blanks. `RAILS_MASTER_KEY` is the content of `development.key` in `.env` and of `test.key` in `.env.test`. `CODEBASE_VOLUME` is the path to this checkout.

4. Install dependencies and Git hooks:

   ```bash
   nvm install && nvm use
   npm install -g corepack && corepack enable
   bundle install && pnpm install
   lefthook install
   ```

5. Start the app, then open <http://localhost:3002>. The first start builds the image, and every start runs pending migrations.

   ```bash
   sh scripts.sh dev up
   ```

6. Optional: `sh scripts.sh dev seed` adds sample skateparks and an admin user from `ADMIN_EMAIL` and `ADMIN_PASSWORD` in `.env`.
7. Optional: to use the project's MCP servers with an AI tool, [export their tokens](.agent-docs/ai-tooling.md#tokens).

## Daily commands

`sh scripts.sh` opens a menu of every development task. The most common ones as direct commands:

```bash
sh scripts.sh dev up        # start the development server
sh scripts.sh test --fast   # run all tests except system tests
sh scripts.sh lint --fix    # fix and check formatting and style
sh scripts.sh ci            # run CI's lint and security checks before a push
```

## Documentation

- [Commands](.agent-docs/commands.md): everything `scripts.sh` can do
- [Operations](.agent-docs/operations.md): environment, CI/CD, troubleshooting, and how to [roll back production](.agent-docs/operations.md#roll-back-a-deploy) or [restore the database](.agent-docs/operations.md#restore-the-database-from-a-backup)
- [Conventions](.agent-docs/conventions.md): code patterns and commit messages
- [Testing](docs/minitest-implementation.md)
- Features: [authentication](docs/authentication-authorization.md), [SEO](docs/seo-guide.md), [site announcements](docs/site-announcements.md), [video suggestions](docs/video-suggestions.md)
- [AGENTS.md](AGENTS.md): project rules, for people and AI agents
