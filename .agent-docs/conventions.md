# Conventions

Project-specific patterns. RuboCop enforces the standard Ruby and Rails ones.

## Translations

| Content                                                              | Where it lives                               |
| -------------------------------------------------------------------- | -------------------------------------------- |
| Per-record, admin-editable (skatepark name, description)             | Mobility attributes, following `I18n.locale` |
| Interface text (buttons, labels, flash, mailers, ARIA, empty states) | `I18n.t`, keys in both `en.yml` and `el.yml` |

```ruby
translates :name, type: :string
translates :description, backend: :action_text
```

Query translated attributes through `.i18n`. Without it, the query reads the raw column instead of the translations:

```ruby
Skatepark.i18n.order(:name)
Skatepark.i18n.where(name: 'foo')
```

RuboCop can flag user-visible strings in Ruby (`Rails/I18nLocaleTexts`). Move them to locale files.

## Rails and Stimulus

- **Strong params:** `params.expect(model: [:field])`, not `params.require(...).permit(...)`.
- **Enums:** `enum :status, { draft: 0, published: 1 }`.
- **Cache invalidation:** in model callbacks that also cover destroy (`after_save` with `after_destroy`, or `after_commit`). See `Skatepark`.
- **Stimulus event handlers:** arrow-function fields, `handleClick = (event) => {}`.

## Commit messages

[Conventional Commits](https://www.conventionalcommits.org/): `<type>(<optional scope>): <subject>`

| Type       | Use for                                    |
| ---------- | ------------------------------------------ |
| `feat`     | New user-facing behavior                   |
| `fix`      | Bug fix                                    |
| `chore`    | Tooling, dependencies, config, maintenance |
| `docs`     | Documentation only                         |
| `refactor` | Restructuring without a behavior change    |
| `test`     | Tests only                                 |
| `ci`       | CI/CD workflows                            |

- **Scope:** the Linear issue when there is one (`SK8-98`), otherwise an area such as `deps`, `ci` or `agents` (AI agents, skills and their config).
- **Subject:** imperative, concise, no trailing period. Merged PRs may append `(#123)`.

```text
feat(SK8-98): Anonymous video suggestions and admin moderation (#101)
fix: improve greek translations for suggestion feature
chore(agents): simplify subagents to two routers and two OpenCode skills
```

Never leave out the type (`Add counter bubbles to admin dashboard`).
