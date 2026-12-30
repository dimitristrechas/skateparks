# Site announcements

Admins publish short bilingual announcements that appear at the bottom of the homepage. They are separate from the seasonal **Go Skate Day** banner (`GoSkateDayCountdownComponent`) at the top. Keep it that way: the two share no model, controller or component.

## Behavior

An announcement is visible when it is `published` and the current time is within its optional `starts_at` and `ends_at` (`SiteAnnouncement.visible`). Lower `position` comes first. With nothing visible, the homepage renders no announcement markup at all.

| Field                  | Rules                                                                                   |
| ---------------------- | --------------------------------------------------------------------------------------- |
| `message` (EN, EL)     | Required in both languages                                                              |
| `link_url`             | Optional. `/path` or `http(s)://…`; `//…` is rejected. External links open in a new tab |
| `link_label` (EN, EL)  | Optional. Falls back to `home.site_announcements.read_more`                             |
| `position`             | Positive and unique                                                                     |
| `starts_at`, `ends_at` | Optional. The end must be after the start                                               |

Admins manage announcements at `/admin/site_announcements`, which also lists drafts and expired ones. Deleting is permanent.

## Implementation notes

- **Position on create** is always assigned by the server: the highest position plus one, under a row lock. The value shown in the form is only a suggestion and is ignored. Admins can change it afterwards; the unique index is the final guard.
- **No caching:** the homepage queries announcements on every request. If traffic grows, consider a cache keyed on the latest `updated_at` (SK8-115).
- **Translations** are eager-loaded in the admin list and the homepage component to avoid N+1 queries.
- **Accessibility:** the region is labelled by its visible heading, and each announcement by its message. Keep both when changing the markup.

## Key files

- `app/models/site_announcement.rb`
- `app/controllers/admin/site_announcements_controller.rb`, `app/views/admin/site_announcements/`
- `app/components/homepage_site_announcements_component.rb` and `.html.erb`
- Text: `home.site_announcements.*` and `admin.site_announcements.*` in both locale files
- Tests: `site_announcement_test.rb`, `site_announcements_controller_test.rb`, `homepage_site_announcements_component_test.rb`, `home_controller_test.rb`
