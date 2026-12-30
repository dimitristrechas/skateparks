---
name: rails-testing
description: >-
  Use when writing, debugging, or reviewing Minitest tests in this Rails app.
  Covers Docker-only test commands, assertions, Mocha stubs, auth helpers, and Mobility patterns.
compatibility: opencode
---

# Rails Testing

Minitest with FactoryBot and Mocha, not RSpec. Before writing tests, read `docs/minitest-implementation.md`: base classes, factories, auth helpers, project patterns and troubleshooting.

```bash
sh scripts.sh test --fast                     # everything except system tests
sh scripts.sh test test/models/foo_test.rb:42 # one file or line
sh scripts.sh test --system [path]            # system tests
```

Never run `bin/rails test` on the host: tests need the Docker database and Redis.

## What to cover

- **Models:** validations, status transitions, scopes (country, city, distance), slugs, translations in `en` and `el`, cache invalidation
- **Controllers:** success and failure responses, guest, user and admin access, rate limits, pagination, query counts on lists
- **Components and helpers:** rendered output, ARIA attributes, both locales
- **System tests:** only a few key journeys

## Debugging a failure

1. Run the single test by line number.
2. Check that the factory builds a valid record before you suspect the model.
3. Check the locale: a missing one makes translated attributes `nil`.
4. Passes alone but fails in the suite: see the guide's troubleshooting section.
