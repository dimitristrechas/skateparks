# Testing guide

Minitest with FactoryBot and Mocha. Tests run in Docker through `scripts.sh`, never on the host:

```bash
sh scripts.sh test                             # all except system tests, with coverage
sh scripts.sh test --fast                      # all except system tests, no coverage
sh scripts.sh test test/models/foo_test.rb:42  # one file or line
sh scripts.sh test --system [path]             # system tests
```

See [commands](../.agent-docs/commands.md) for changed-file runs and running a test by name.

## Test types

| Type        | Directory           | Base class                                                              |
| ----------- | ------------------- | ----------------------------------------------------------------------- |
| Models      | `test/models/`      | `ActiveSupport::TestCase`                                               |
| Controllers | `test/controllers/` | `ActionDispatch::IntegrationTest`                                       |
| Components  | `test/components/`  | `ViewComponent::TestCase`                                               |
| Helpers     | `test/helpers/`     | `ActionView::TestCase`                                                  |
| Mailers     | `test/mailers/`     | `ActionMailer::TestCase`                                                |
| Jobs        | `test/jobs/`        | `ActiveSupport::TestCase`                                               |
| Workers     | `test/workers/`     | `ActiveSupport::TestCase`                                               |
| Library     | `test/lib/`         | `ActiveSupport::TestCase`                                               |
| Channels    | `test/channels/`    | `ActionCable::Connection::TestCase` or `ActionCable::Channel::TestCase` |
| System      | `test/system/`      | `ApplicationSystemTestCase`                                             |

CI does not run `test/lib/`, so run those tests locally.

## Conventions

- Name tests after behavior. Both `def test_requires_name` and `test 'requires name' do` are in use; match the file.
- Test one behavior per test.
- `assert_equal` takes the expected value first.
- Assert membership, not exact collections, because fixtures and other setup may add records:

  ```ruby
  assert_includes Skatepark.published, @published_skatepark
  assert_not_includes Skatepark.published, @draft_skatepark
  ```

## Test data

Use factories. `build` does not save the record, so prefer it for validation tests.

```ruby
build(:skatepark, name_en: 'Custom', name_el: 'Προσαρμοσμένο')
create(:skatepark, :draft, :us_location)
create(:user, :admin)
```

| Factory              | Traits                                                  | Options                  |
| -------------------- | ------------------------------------------------------- | ------------------------ |
| `:skatepark`         | `:draft`, `:archived`, `:us_location`                   | `skatepark_images_count` |
| `:skatepark_image`   |                                                         | `image_fixture`          |
| `:skatepark_video`   | `:pending`, `:rejected`                                 |                          |
| `:popular_skatepark` |                                                         |                          |
| `:site_announcement` | `:draft`, `:scheduled_future`, `:expired`, `:with_link` |                          |
| `:user`              | `:admin`, `:banned`                                     |                          |

- `:skatepark` attaches a cover image and two gallery images from `test/fixtures/files/`, because the model requires them.
- Sessions have no factory. Use `user.sessions.create!`.
- Only `users` and `audit_logs` have fixtures: `users(:one)`, `audit_logs(:one)`.

## Patterns

### Authentication

`login_as` creates a real session and its signed cookie. It exists only in integration tests; system tests use `sign_in_as(user)`.

```ruby
def test_requires_admin
  login_as(create(:user))
  get admin_users_path
  assert_redirected_to root_path
end
```

Without `login_as` the request is a guest's, and protected pages redirect to `new_session_path`.

### Query-count guards

Guard busy lists against N+1 queries: capture the SQL of a request and limit how often each table is queried.

```ruby
queries = capture_sql_queries { get skateparks_path(sort: 'popular') }
assert_operator count_matching_queries(queries, /FROM "skatepark_images"/), :<=, 1
```

`capture_sql_queries` and `count_matching_queries` are private methods of the test classes that use them, such as `test/controllers/skateparks_controller_test.rb`.

### Translations

When you add interface text, check it in both locales by passing `locale` in the path. For an example, see `test_get_index_renders_translated_header_logo_alt_per_locale` in `HomeControllerTest`. For model attributes, use `I18n.with_locale(:el) { … }`.

### Components

Wrap components that call route helpers in `with_request_url`:

```ruby
with_request_url '/' do
  render_inline(HomepageSkateparkCardComponent.new(skatepark: create(:skatepark), badge_type: :new))
  assert_selector 'a[href]'
end
```

### Stubs and expectations

```ruby
SomeClass.any_instance.stubs(:method_name).returns(value)
Rails.cache.expects(:delete).with(Skatepark.homepage_popular_cache_key).once
```

### Caching

The cache is active in tests (`:memory_store`). Call `Rails.cache.clear` in `setup` when a test depends on cached data.

### File uploads

Use `fixture_file_upload('sample_image1.jpg')` in tests. It is undefined in factories, which run outside a test, so use this there:

```ruby
Rack::Test::UploadedFile.new(Rails.root.join('test/fixtures/files/sample_image1.jpg'), 'image/jpeg')
```

## Troubleshooting

- **Passes alone, fails in the suite:** look for cached data that was not cleared, or an assertion that expects an empty table. Tests already run in transactions.
- **Database errors on every test:** run `sh scripts.sh test-server schema-load`.
- **"Cannot generate URL for attachment":** `config/environments/test.rb` sets `ActiveStorage::Current.url_options` in middleware, so check that the code runs inside a request.
- **Coverage looks too low:** old results were merged in. Delete `coverage/` and run the full suite. Parallel workers each report separately, and `test/test_helper.rb` merges them.
