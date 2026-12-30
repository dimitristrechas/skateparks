# Video suggestions

Visitors can suggest a YouTube video for a skatepark without logging in. Admins review each suggestion before it appears on the public page.

## Lifecycle

Suggestions and admin-added videos share the `skatepark_videos` table and differ by `status`:

| Status     | Meaning                                                                              |
| ---------- | ------------------------------------------------------------------------------------ |
| `pending`  | Waiting for review. New suggestions start here                                       |
| `active`   | Shown on the skatepark page. Videos that admins add in the skatepark form start here |
| `rejected` | Hidden. The same video can be suggested again, which deletes the rejected row        |

- `skatepark_id` is where the video is or will be shown. `proposed_skatepark_id` is where the visitor suggested it and never changes.
- `position` matters only for active videos. Others have `0`.
- `skateparks.skatepark_videos_count` counts **active** videos only.
- Activating a video, or deactivating or deleting an active one, clears the homepage caches.

## Public form

The Videos tab of a skatepark page has a "Suggest a video" tile that opens a `<dialog>`. `Skateparks::VideoSuggestionsController#create` answers with a Turbo Stream that replaces the feedback area, or an HTML redirect. Only published skateparks accept suggestions; others return 404.

**Abuse prevention:**

- 5 requests per 15 minutes per IP, and 60 per hour per skatepark
- A hidden `website` field: bots that fill it in see a success message, but nothing is saved

## Validation

The browser checks the URL first (`app/javascript/lib/youtube_url.js`), but the server decides (`SkateparkVideo.extract_video_id`). Change both together. They accept `youtube.com` and `m.youtube.com` (`/watch?v=`, `/shorts/`, `/embed/`, `/v/`), `youtu.be`, and `youtube-nocookie.com/embed/`. URLs can have up to 255 characters.

A video can be pending or active only once per skatepark. A partial unique index on `(skatepark_id, youtube_video_id)` enforces this, and controllers turn a lost race (`RecordNotUnique`) into the normal validation error. `SkateparkVideoUrlUniqueness` catches duplicates within one submission of the admin skatepark form.

## Admin review

`/admin/video_suggestions` lists pending suggestions, newest first.

- **Activate** publishes the video on the assigned skatepark. Admins can first pick another published skatepark in a searchable dialog (`Admin::SkateparkPickerComponent`, up to 20 results per search). The next position is assigned while the skatepark row is locked.
- **Reject** hides the suggestion.

## Key files

- `app/models/skatepark_video.rb`, `app/models/concerns/skatepark_video_url_uniqueness.rb`
- `app/controllers/skateparks/video_suggestions_controller.rb`, `app/views/skateparks/_video_suggestion_*.html.erb`
- `app/controllers/admin/video_suggestions_controller.rb`, `app/views/admin/video_suggestions/`
- `app/controllers/concerns/admin/skatepark_video_management.rb`: videos in the admin skatepark form
- `app/javascript/controllers/skatepark_video_suggestion_controller.js`
- Text: `skateparks.video_suggestion.*`, `admin.video_suggestions.*` and `activerecord.errors.models.skatepark_video.*` in both locale files
- Tests: `skatepark_video_test.rb` and both `video_suggestions_controller_test.rb` files
