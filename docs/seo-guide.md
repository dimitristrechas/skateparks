# SEO guide

How skateparks.gr handles page metadata, locale URLs, structured data and the sitemap.

## Page metadata

Controllers set `@title`, `@meta_description` and `@meta_image`. The layout, `SeoHelper` and `SchemaHelper` read them, and fall back to `application.title`, `application.meta_description` and `logo-og.png`.

| Page                | Title and description                                                    | JSON-LD type                  |
| ------------------- | ------------------------------------------------------------------------ | ----------------------------- |
| Homepage            | Site defaults                                                            | `WebPage`                     |
| Skateparks index    | `skateparks.index.*`, naming the filtered location                       | `CollectionPage` + `ItemList` |
| Skatepark           | `seo_title`, `seo_description` (below); the only page with its own image | `SportsActivityLocation`      |
| Skatepark not found | `skateparks.not_found_title`, `skateparks.not_found`; 404 and `noindex`  | none                          |
| About               | `about.title`, `about_details`                                           | `WebPage`                     |
| Contact             | `contact`, `contact_details`                                             | `WebPage`                     |
| Privacy             | `privacy.title`, `privacy.meta_description`                              | `WebPage`                     |
| Admin               | Site defaults                                                            | `WebPage`                     |

Every page also has `Organization` and `WebSite` JSON-LD.

**Open Graph and Twitter tags always use English**, whatever the page's locale, so link previews are predictable (SK8-99). `SeoHelper` works this out for skateparks and static pages. Other pages can set `@social_title` and `@social_description`, as the index does.

### Skateparks

Admins can override the title and description per language in the **SEO** section of the skatepark form. An override is used as written; the form recommends 60 and 160 characters, but nothing enforces it. Without one:

- **Title:** `{name} Skatepark | Skateparks.gr` in English and `Skatepark {name} | Skateparks.gr` in Greek. A name that already contains "skatepark" is not given it twice.
- **Description:** the page text, cut at a word boundary to 160 characters.

## URLs

- **Locale:** English URLs have no `locale` parameter and Greek ones use `?locale=el`. `?locale=en` redirects (301) to the clean URL.
- **Skatepark paths:** `/skateparks/{id}-{slug}`. The slug comes from the English name in both languages. An outdated slug redirects (301) to the current one, so renaming needs no manual redirect.
- **Merged skateparks:** when an ID goes away, add a 301 to the production block in `config/routes.rb`.
- **Canonical and hreflang:** on every page except `/admin`. They keep only `country_code`, `city_id`, `sort` and `page` from the query (`LOCALE_ALTERNATE_PARAMS`). `x-default` points at English.
- **Host:** canonical, hreflang, `og:url` and JSON-LD URLs use HTTPS and `config.x.canonical_host` (`www.skateparks.gr` in production), whichever host was requested.

## Crawling

- **`public/robots.txt`** blocks `/admin/` and points to the sitemap.
- **Robots meta tag:** `index, follow` by default. The static error pages in `public/` and the skatepark 404 page use `noindex`.
- **Google Search Console** is verified by `public/google21aa4f7f015004e1.html`.

### Sitemap

`config/sitemap.rb` lists the homepage, index, static pages and published skateparks, once per locale with hreflang alternates. Filtered and paginated index URLs are left out. The output, `public/sitemap.xml.gz`, is gitignored.

It is generated on every deploy (`Procfile`, in the background, retried every 5 minutes until it succeeds) and on Sundays at 3:00 (`SitemapWorker`).

- **Keep the `Procfile` retry loop a child of the web shell.** If it is detached with `( … & )`, foreman (PID 1) inherits it and shuts the container down when it finishes.
- `lib/atomic_sitemap_adapter.rb` replaces the file in one step, so requests never get a partial sitemap.
- `lib/middleware/sitemap_cache_control.rb` caches the sitemap for one hour, because other public files are cached for a year.

## Common changes

**Site-wide or static page text:** edit the keys above in both `en.yml` and `el.yml`.

**New public page:**

1. Set `@title` and `@meta_description` in the controller from keys in both locale files, and `@meta_image` if it needs its own image.
2. For English social tags, add the page to `STATIC_SOCIAL_COPY` in `SeoHelper`.
3. Add it to `config/sitemap.rb`.
4. It gets `WebPage` JSON-LD automatically. For another type, add a case to `json_ld_schema`.

**Keep a page out of search results:**

```erb
<% content_for :meta_robot do %>
  <meta name="robots" content="noindex, nofollow">
<% end %>
```

## Known gaps

- `contact_details` is just "Contact", which makes a weak search snippet.
- `sameAs` in the `Organization` schema is empty until there are social profiles to list.
- Filter parameters stay in canonical URLs on any page, including skatepark pages.
- Untested: JSON-LD in rendered pages, the full skatepark and collection schemas, the generated sitemap file, and the homepage's default metadata.

## Key files

- `app/helpers/seo_helper.rb`, `app/helpers/schema_helper.rb`
- `app/views/layouts/application.html.erb`, `app/views/application/_{title,description}.html.erb`
- `app/models/skatepark.rb`, `app/controllers/concerns/skatepark_index_metadata.rb`, `app/controllers/home_controller.rb`
- `config/sitemap.rb`, `lib/sitemap_locale_helper.rb`, `app/workers/sitemap_worker.rb`
- Tests: `seo_helper_test.rb`, `schema_helper_test.rb`, `sitemap_locale_helper_test.rb`, `atomic_sitemap_adapter_test.rb`, `sitemap_worker_test.rb`, and the skatepark and home controller tests
