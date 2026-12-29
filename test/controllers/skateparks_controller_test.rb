require 'test_helper'

class SkateparksControllerTest < ActionDispatch::IntegrationTest
  include ActionView::Helpers::SanitizeHelper
  include Rails.application.routes.url_helpers

  def setup
    Rails.cache.clear
    @skatepark = create(:skatepark)
  end

  def test_show_links_back_to_all_skateparks
    get skatepark_path(@skatepark)

    assert_select "a[href='#{skateparks_path}']", text: 'Back to all skateparks'
  end

  def test_get_index_returns_success_and_assigns_skateparks
    get skateparks_path

    assert_response :success
    assert_includes assigns(:skateparks), @skatepark
  end

  def test_get_index_shows_only_published_skateparks
    published_skatepark = create(:skatepark)
    draft_skatepark = create(:skatepark, :draft)
    archived_skatepark = create(:skatepark, :archived)

    get skateparks_path

    assert_includes assigns(:skateparks), published_skatepark
    assert_not_includes assigns(:skateparks), draft_skatepark
    assert_not_includes assigns(:skateparks), archived_skatepark
  end

  def test_get_index_filters_by_country_code
    greece_skatepark = create(:skatepark, country_code: 'GR')
    us_skatepark = create(:skatepark, :us_location)

    get skateparks_path(country_code: 'US')

    assert_includes assigns(:skateparks), us_skatepark
    assert_not_includes assigns(:skateparks), greece_skatepark
  end

  def test_get_index_filters_by_country_code_and_city
    athens_skatepark = create(:skatepark, city_geoname_id: 264_371)
    thessaloniki_skatepark = create(:skatepark, city_geoname_id: 734_077)
    us_skatepark = create(:skatepark, :us_location)

    get skateparks_path(country_code: 'GR', city_id: 264_371)

    assert_includes assigns(:skateparks), athens_skatepark
    assert_not_includes assigns(:skateparks), thessaloniki_skatepark
    assert_not_includes assigns(:skateparks), us_skatepark
  end

  def test_get_index_ignores_city_filter_when_country_code_missing
    athens_skatepark = create(:skatepark, city_geoname_id: 264_371)
    thessaloniki_skatepark = create(:skatepark, city_geoname_id: 734_077)

    get skateparks_path(city_id: 264_371)

    assert_includes assigns(:skateparks), athens_skatepark
    assert_includes assigns(:skateparks), thessaloniki_skatepark
  end

  def test_get_index_returns_all_published_skateparks_with_no_filters
    greece_park = create(:skatepark)
    us_park = create(:skatepark, :us_location)

    get skateparks_path

    assert_includes assigns(:skateparks), greece_park
    assert_includes assigns(:skateparks), us_park
  end

  def test_get_index_accepts_page_parameter
    get skateparks_path(page: 2)

    assert_response :success
  end

  def test_get_index_returns_skateparks_in_alphabetical_order
    create(:skatepark, name_en: 'Zebra Park', name_el: 'Zebra Park')
    create(:skatepark, name_en: 'Alpha Park', name_el: 'Alpha Park')
    create(:skatepark, name_en: 'Middle Park', name_el: 'Middle Park')

    get skateparks_path
    names = assigns(:skateparks).map(&:name)

    assert_equal names.sort, names
  end

  def test_get_index_sorts_by_popular_visits_count_desc_with_alphabetical_tie_break
    @skatepark.update!(name_en: 'Zeta Park', name_el: 'Zeta Park', visits_count: 5)
    alpha_tied = create(:skatepark, name_en: 'Alpha Park', name_el: 'Alpha Park', visits_count: 5)
    most_visited = create(:skatepark, name_en: 'Middle Park', name_el: 'Middle Park', visits_count: 20)

    get skateparks_path(sort: 'popular')

    assert_equal [most_visited.id, alpha_tied.id, @skatepark.id], assigns(:skateparks).map(&:id)
  end

  def test_get_index_sorts_by_newest_created_at_desc
    @skatepark.update!(created_at: 3.days.ago)
    middle_park = create(:skatepark, created_at: 2.days.ago)
    newest_park = create(:skatepark, created_at: 1.day.ago)

    get skateparks_path(sort: 'newest')

    assert_equal [newest_park.id, middle_park.id, @skatepark.id], assigns(:skateparks).map(&:id)
  end

  def test_get_index_falls_back_to_alphabetical_order_when_sort_param_is_invalid
    create(:skatepark, name_en: 'Zebra Park', name_el: 'Zebra Park', visits_count: 50)
    create(:skatepark, name_en: 'Alpha Park', name_el: 'Alpha Park', visits_count: 1)

    get skateparks_path(sort: 'invalid')
    names = assigns(:skateparks).map(&:name)

    assert_equal names.sort, names
  end

  def test_get_index_combines_country_filter_with_popular_sort
    us_popular = create(:skatepark, :us_location, name_en: 'US Popular', name_el: 'US Popular', visits_count: 30)
    us_less = create(:skatepark, :us_location, name_en: 'US Less', name_el: 'US Less', visits_count: 5)
    create(:skatepark, country_code: 'GR', visits_count: 100)

    get skateparks_path(country_code: 'US', sort: 'popular')

    assert_equal [us_popular.id, us_less.id], assigns(:skateparks).map(&:id)
  end

  def test_get_index_combines_distance_filter_with_popular_sort
    near_less_popular = create_us_skatepark(name: 'Near Park', lat: 0.0, lng: 0.05)
    near_less_popular.update!(visits_count: 3)
    farther_more_popular = create_us_skatepark(name: 'Farther Popular Park', lat: 0.0, lng: 0.1)
    farther_more_popular.update!(visits_count: 25)
    outside_radius = create_us_skatepark(name: 'Outside Park', lat: 0.0, lng: 0.5)
    outside_radius.update!(visits_count: 100)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0, distance: 25, sort: 'popular')

    assert_equal [farther_more_popular.id, near_less_popular.id], assigns(:skateparks).map(&:id)
  end

  def test_get_index_combines_distance_filter_with_newest_sort
    older_near = create_us_skatepark(name: 'Older Near Park', lat: 0.0, lng: 0.05)
    older_near.update!(created_at: 2.days.ago)
    newer_farther = create_us_skatepark(name: 'Newer Farther Park', lat: 0.0, lng: 0.1)
    newer_farther.update!(created_at: 1.day.ago)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0, distance: 25, sort: 'newest')

    assert_equal [newer_farther.id, older_near.id], assigns(:skateparks).map(&:id)
  end

  def test_get_index_renders_sort_segmented_control_with_selected_option
    get skateparks_path(sort: 'popular')

    assert_response :success
    assert_select 'details input[name="sort"][type="radio"]', count: 0
    assert_select 'input#sort_popular[type="radio"][name="sort"][value="popular"][checked="checked"]'
    assert_select 'input#sort_nearest[data-action="change->skateparks--geolocation#selectNearestSort"]'
    assert_select 'input[name="sort"][type="radio"][data-action="change->skateparks--filters#submitForm"]', count: 3
  end

  def test_get_index_sorts_by_nearest_without_distance_filter_when_coordinates_present
    nearest_skatepark = create_us_skatepark(name: 'Zebra Near Park', lat: 0.0, lng: 0.05)
    farthest_skatepark = create_us_skatepark(name: 'Alpha Far Park', lat: 0.0, lng: 0.5)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0, sort: 'nearest')

    assert_equal [nearest_skatepark.id, farthest_skatepark.id], assigns(:skateparks).map(&:id)
    assert_select 'input#sort_nearest[checked="checked"]'
  end

  def test_get_index_falls_back_to_alphabetical_when_sort_nearest_has_no_coordinates
    create_us_skatepark(name: 'Zebra Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Alpha Park', lat: 0.0, lng: 0.5)

    get skateparks_path(country_code: 'US', sort: 'nearest')
    names = assigns(:skateparks).map(&:name)

    assert_equal names.sort, names
    assert_select 'input#sort_alphabetical[checked="checked"]'
  end

  def test_get_index_combines_distance_filter_with_alphabetical_sort
    zebra_near = create_us_skatepark(name: 'Zebra Near Park', lat: 0.0, lng: 0.05)
    alpha_farther = create_us_skatepark(name: 'Alpha Farther Park', lat: 0.0, lng: 0.1)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0, distance: 25, sort: 'alphabetical')

    assert_equal [alpha_farther.id, zebra_near.id], assigns(:skateparks).map(&:id)
    assert_select 'input#sort_alphabetical[checked="checked"]'
  end

  def test_get_index_filters_by_distance
    nearby_skatepark = create_us_skatepark(name: 'Nearby Park', lat: 0.0, lng: 0.05)
    faraway_skatepark = create_us_skatepark(name: 'Faraway Park', lat: 0.0, lng: 0.5)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0, distance: 10)

    assert_includes assigns(:skateparks), nearby_skatepark
    assert_not_includes assigns(:skateparks), faraway_skatepark
  end

  def test_get_index_orders_distance_results_by_nearest_first
    nearest_skatepark = create_us_skatepark(name: 'Nearest Park', lat: 0.0, lng: 0.05)
    middle_skatepark = create_us_skatepark(name: 'Middle Park', lat: 0.0, lng: 0.1)
    farthest_skatepark = create_us_skatepark(name: 'Farthest Park', lat: 0.0, lng: 0.2)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0, distance: 25)

    assert_equal [nearest_skatepark.id, middle_skatepark.id, farthest_skatepark.id], assigns(:skateparks).map(&:id)
  end

  def test_get_index_combines_distance_country_and_city_filters
    athens_skatepark = create(:skatepark, name_en: 'Athens Park', name_el: 'Athens Park',
                                          city_geoname_id: 264_371, lat: 0.0, lng: 0.05)
    thessaloniki_skatepark = create(:skatepark, name_en: 'Thessaloniki Park', name_el: 'Thessaloniki Park',
                                                city_geoname_id: 734_077, lat: 0.0, lng: 0.05)

    get skateparks_path(country_code: 'GR', city_id: 264_371, lat: 0, lng: 0, distance: 25)

    assert_includes assigns(:skateparks), athens_skatepark
    assert_not_includes assigns(:skateparks), thessaloniki_skatepark
  end

  def test_get_index_falls_back_to_alphabetical_order_when_distance_params_are_invalid
    create_us_skatepark(name: 'Zebra Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Alpha Park', lat: 0.0, lng: 0.15)
    create_us_skatepark(name: 'Middle Park', lat: 0.0, lng: 0.3)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0, distance: 15)
    names = assigns(:skateparks).map(&:name)

    assert_equal names.sort, names
  end

  def test_get_index_falls_back_to_alphabetical_when_lat_missing
    create_us_skatepark(name: 'Zebra Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Alpha Park', lat: 0.0, lng: 0.15)

    get skateparks_path(country_code: 'US', lng: 0, distance: 10)
    names = assigns(:skateparks).map(&:name)

    assert_response :success
    assert_equal names.sort, names
  end

  def test_get_index_falls_back_to_alphabetical_when_lng_missing
    create_us_skatepark(name: 'Zebra Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Alpha Park', lat: 0.0, lng: 0.15)

    get skateparks_path(country_code: 'US', lat: 0, distance: 10)
    names = assigns(:skateparks).map(&:name)

    assert_response :success
    assert_equal names.sort, names
  end

  def test_get_index_falls_back_to_alphabetical_when_distance_missing
    create_us_skatepark(name: 'Zebra Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Alpha Park', lat: 0.0, lng: 0.15)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0)
    names = assigns(:skateparks).map(&:name)

    assert_response :success
    assert_equal names.sort, names
  end

  def test_get_index_falls_back_to_alphabetical_with_non_numeric_coordinates
    create_us_skatepark(name: 'Zebra Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Alpha Park', lat: 0.0, lng: 0.15)

    get skateparks_path(country_code: 'US', lat: 'abc', lng: 'xyz', distance: 10)
    names = assigns(:skateparks).map(&:name)

    assert_response :success
    assert_equal names.sort, names
  end

  def test_get_index_falls_back_to_alphabetical_with_out_of_range_lat
    create_us_skatepark(name: 'Zebra Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Alpha Park', lat: 0.0, lng: 0.15)

    get skateparks_path(country_code: 'US', lat: 100, lng: 0, distance: 10)
    names = assigns(:skateparks).map(&:name)

    assert_response :success
    assert_equal names.sort, names
  end

  def test_get_index_falls_back_to_alphabetical_with_out_of_range_lng
    create_us_skatepark(name: 'Zebra Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Alpha Park', lat: 0.0, lng: 0.15)

    get skateparks_path(country_code: 'US', lat: 0, lng: 200, distance: 10)
    names = assigns(:skateparks).map(&:name)

    assert_response :success
    assert_equal names.sort, names
  end

  def test_get_index_assigns_distance_attribute_when_distance_filter_is_active
    nearby_skatepark = create_us_skatepark(name: 'Nearby Park', lat: 0.0, lng: 0.05)

    get skateparks_path(country_code: 'US', lat: 0, lng: 0, distance: 10)

    filtered_skatepark = assigns(:skateparks).find { |skatepark| skatepark.id == nearby_skatepark.id }

    assert_respond_to filtered_skatepark, :distance
    assert_not_nil filtered_skatepark.distance
  end

  def test_get_index_with_distance_avoids_n_plus_one_queries_for_listing_fields
    create_us_skatepark(name: 'Nearby Park', lat: 0.0, lng: 0.05)
    create_us_skatepark(name: 'Middle Park', lat: 0.0, lng: 0.1)
    create_us_skatepark(name: 'Far Park', lat: 0.0, lng: 0.2)

    queries = capture_sql_queries do
      get skateparks_path(country_code: 'US', lat: 0, lng: 0, distance: 25)
    end

    assert_operator count_matching_queries(queries, /mobility_string_translations/), :<=, 1
    assert_operator count_matching_queries(queries, /active_storage_attachments/), :<=, 1
    assert_operator count_matching_queries(queries, /active_storage_blobs/), :<=, 1
    assert_operator count_matching_queries(queries, /FROM "skatepark_images"/), :<=, 1
  end

  def test_get_index_with_popular_sort_avoids_n_plus_one_queries_for_listing_fields
    create(:skatepark, visits_count: 10)
    create(:skatepark, visits_count: 20)
    create(:skatepark, visits_count: 30)

    queries = capture_sql_queries do
      get skateparks_path(sort: 'popular')
    end

    assert_operator count_matching_queries(queries, /FROM "mobility_string_translations"/), :<=, 1
    assert_operator count_matching_queries(queries, /active_storage_attachments/), :<=, 1
    assert_operator count_matching_queries(queries, /active_storage_blobs/), :<=, 1
    assert_operator count_matching_queries(queries, /FROM "skatepark_images"/), :<=, 1
  end

  def test_get_index_with_alphabetical_sort_avoids_n_plus_one_queries_for_listing_fields
    create(:skatepark, name_en: 'Alpha Park', name_el: 'Alpha Park')
    create(:skatepark, name_en: 'Beta Park', name_el: 'Beta Park')
    create(:skatepark, name_en: 'Gamma Park', name_el: 'Gamma Park')

    queries = capture_sql_queries do
      get skateparks_path
    end

    assert_operator count_matching_queries(queries, /FROM "mobility_string_translations"/), :<=, 1
    assert_operator count_matching_queries(queries, /active_storage_attachments/), :<=, 1
    assert_operator count_matching_queries(queries, /active_storage_blobs/), :<=, 1
    assert_operator count_matching_queries(queries, /FROM "skatepark_images"/), :<=, 1
  end

  def test_get_index_assigns_countries_from_cache
    Rails.cache.clear
    create(:skatepark, country_code: 'GR')

    get skateparks_path

    assert_instance_of Array, assigns(:countries)
    assert_instance_of ISO3166::Country, assigns(:countries).first
  end

  def test_get_index_assigns_empty_cities_when_no_country_selected
    get skateparks_path

    assert_equal [], assigns(:cities)
  end

  def test_get_index_assigns_cities_used_by_published_skateparks
    create(:skatepark, city_geoname_id: 734_077)

    get skateparks_path(country_code: 'GR')

    city_ids = assigns(:cities).pluck('id')

    assert_includes city_ids, 264_371
    assert_includes city_ids, 734_077
  end

  def test_get_show_returns_success_and_assigns_skatepark
    get skatepark_path(@skatepark)

    assert_response :success
    assert_equal @skatepark, assigns(:skatepark)
  end

  def test_get_show_increments_visits_count_once_per_session
    assert_difference -> { @skatepark.reload.visits_count }, 1 do
      get skatepark_path(@skatepark)
    end

    assert_no_difference -> { @skatepark.reload.visits_count } do
      get skatepark_path(@skatepark)
    end
  end

  def test_get_show_does_not_increment_visits_count_for_bot_user_agent
    assert_no_difference -> { @skatepark.reload.visits_count } do
      get skatepark_path(@skatepark), headers: { 'HTTP_USER_AGENT' => 'Mozilla/5.0 (compatible; Googlebot/2.1)' }
    end
  end

  def test_get_show_does_not_increment_visits_count_for_prefetch_requests
    assert_no_difference -> { @skatepark.reload.visits_count } do
      get skatepark_path(@skatepark), headers: { 'Sec-Purpose' => 'prefetch' }
    end
  end

  def test_get_show_does_not_increment_visits_count_for_turbo_prefetch_requests
    assert_no_difference -> { @skatepark.reload.visits_count } do
      get skatepark_path(@skatepark), headers: { 'X-Sec-Purpose' => 'prefetch' }
    end
  end

  def test_get_show_does_not_increment_visits_count_for_head_requests
    assert_no_difference -> { @skatepark.reload.visits_count } do
      head skatepark_path(@skatepark)
    end
  end

  def test_get_show_returns_not_found_for_draft_skatepark
    draft_skatepark = create(:skatepark, :draft)

    get skatepark_path(draft_skatepark)

    assert_skatepark_not_found
  end

  def test_get_show_returns_not_found_for_archived_skatepark
    archived_skatepark = create(:skatepark, :archived)

    get skatepark_path(archived_skatepark)

    assert_skatepark_not_found
  end

  def test_get_show_sets_meta_tags
    get skatepark_path(@skatepark)

    assert_equal @skatepark.seo_title, assigns(:title)
    assert_equal @skatepark.seo_description, assigns(:meta_description)
    assert_equal url_for(@skatepark.cover_image), assigns(:meta_image)
  end

  def test_get_show_sets_custom_seo_meta_tags
    @skatepark.update!(meta_title_en: 'Custom Title', meta_description_en: 'Custom meta description.')

    get skatepark_path(@skatepark)

    assert_equal 'Custom Title', assigns(:title)
    assert_equal 'Custom meta description.', assigns(:meta_description)
  end

  def test_get_show_renders_canonical_url_without_default_locale_param
    get skatepark_path(@skatepark)

    assert_response :success
    assert_includes response.body, %(rel="canonical" href="https://www.example.com/skateparks/#{@skatepark.to_param}")
  end

  def test_get_show_renders_hreflang_alternate_links
    get skatepark_path(@skatepark)

    assert_response :success
    base_url = "https://www.example.com/skateparks/#{@skatepark.to_param}"

    assert_includes response.body, %(hreflang="en" href="#{base_url}")
    assert_includes response.body, %(hreflang="el" href="#{base_url}?locale=el")
    assert_includes response.body, %(hreflang="x-default" href="#{base_url}")
  end

  def test_get_show_hreflang_links_point_to_each_locale_on_greek_page
    get skatepark_path(@skatepark, locale: :el)

    url = "https://www.example.com/skateparks/#{@skatepark.to_param}"

    assert_select 'link[rel=canonical][href=?]', "#{url}?locale=el"
    assert_select 'link[hreflang=en][href=?]', url
    assert_select 'link[hreflang=el][href=?]', "#{url}?locale=el"
    assert_select 'link[hreflang=x-default][href=?]', url
  end

  def test_get_show_uses_canonical_host_for_canonical_and_og_url
    get_on_apex_host skatepark_path(@skatepark)

    url = "https://www.skateparks.gr/skateparks/#{@skatepark.to_param}"

    assert_select 'link[rel=canonical][href=?]', url
    assert_select 'meta[property="og:url"][content=?]', url
  end

  def test_get_show_uses_canonical_host_for_hreflang_links
    get_on_apex_host skatepark_path(@skatepark)

    url = "https://www.skateparks.gr/skateparks/#{@skatepark.to_param}"

    assert_select 'link[hreflang=en][href=?]', url
    assert_select 'link[hreflang=el][href=?]', "#{url}?locale=el"
    assert_select 'link[hreflang=x-default][href=?]', url
  end

  def test_json_ld_uses_canonical_host
    [root_path, skateparks_path, skatepark_path(@skatepark)].each do |path|
      get_on_apex_host path

      hosts = json_ld_urls.map { |url| URI(url).host }.uniq

      assert_equal ['www.skateparks.gr'], hosts, path
    end
  end

  def test_get_show_renders_twitter_card_tags
    get skatepark_path(@skatepark)

    assert_response :success
    assert_includes response.body, 'name="twitter:card" content="summary_large_image"'
    assert_includes response.body, %(name="twitter:title" content="#{@skatepark.seo_title}")
  end

  def test_get_show_uses_greek_seo_overrides_with_el_locale
    @skatepark.update!(meta_title_el: 'Προσαρμοσμένος τίτλος', meta_description_el: 'Προσαρμοσμένη περιγραφή.')

    get skatepark_path(@skatepark, locale: :el)

    assert_equal 'Προσαρμοσμένος τίτλος', assigns(:title)
    assert_equal 'Προσαρμοσμένη περιγραφή.', assigns(:meta_description)
  end

  def test_get_show_renders_default_locale_social_copy_with_el_locale
    @skatepark.update!(
      meta_title_en: 'English SEO Title',
      meta_title_el: 'Προσαρμοσμένος τίτλος',
      meta_description_en: 'English SEO description.',
      meta_description_el: 'Προσαρμοσμένη περιγραφή.'
    )

    get skatepark_path(@skatepark, locale: :el)
    body = response.body

    assert_response :success
    assert_includes body, 'property="og:title" content="English SEO Title"'
    assert_includes body, 'property="og:description" content="English SEO description."'
    assert_includes body, 'name="twitter:description" content="English SEO description."'
  end

  def test_get_show_keeps_localized_title_with_default_locale_social_locale_tags
    @skatepark.update!(meta_title_el: 'Προσαρμοσμένος τίτλος')

    get skatepark_path(@skatepark, locale: :el)
    body = response.body

    assert_response :success
    assert_includes body, 'Προσαρμοσμένος τίτλος'
    assert_includes body, 'property="og:locale" content="en_US"'
    assert_includes body, 'property="og:locale:alternate" content="el_GR"'
  end

  def test_get_index_renders_default_locale_social_tags_with_el_locale
    get skateparks_path(locale: :el)

    assert_response :success
    english_description = CGI.escapeHTML(I18n.t('skateparks.index.meta_description', locale: :en))

    assert_includes response.body, %(property="og:description" content="#{english_description}")
    assert_includes response.body, 'property="og:locale" content="en_US"'
  end

  def test_get_show_returns_not_found_when_skatepark_missing
    get skatepark_path('nonexistent-id')

    assert_skatepark_not_found
  end

  def test_get_show_redirects_stale_slug_to_canonical_url
    get skatepark_path("#{@skatepark.id}-wrong-slug-name")

    assert_response :moved_permanently
    assert_redirected_to skatepark_path(@skatepark)
  end

  def test_get_show_stale_slug_redirect_ignores_conflicting_id_query_param
    get "/skateparks/#{@skatepark.id}-wrong-slug-name?id=999999&utm_source=share"

    assert_response :moved_permanently
    assert_redirected_to "/skateparks/#{@skatepark.to_param}?id=999999&utm_source=share"
  end

  def test_get_show_stale_slug_redirect_keeps_locale_and_query_params
    get "/skateparks/#{@skatepark.id}-wrong-slug-name?locale=el&utm_source=share"

    assert_redirected_to "/skateparks/#{@skatepark.to_param}?locale=el&utm_source=share"
  end

  def test_get_show_redirects_stale_slug_preserving_locale
    get skatepark_path("#{@skatepark.id}-wrong-slug-name", locale: :el)

    assert_response :moved_permanently
    assert_redirected_to skatepark_path(@skatepark, locale: :el)
  end

  def test_get_show_includes_videos_tab_when_no_active_videos
    get skatepark_path(@skatepark)

    assert_response :success
    assert_includes response.body, 'videos-tab'
    assert_includes response.body, I18n.t('skateparks.video_suggestion.cta')
    assert_includes response.body, 'video_suggestion_dialog'
  end

  def test_importmap_includes_video_suggestion_assets
    get root_path

    assert_response :success

    importmap_json = response.body[%r{type="importmap"[^>]*>(\{.*?\})</script>}m, 1]

    assert importmap_json, 'expected importmap script on page'

    imports = JSON.parse(importmap_json).fetch('imports')

    assert imports.key?('controllers/skatepark_video_suggestion_controller')
    assert imports.key?('lib/youtube_url')
  end

  def test_get_show_does_not_render_pending_videos
    create(:skatepark_video, :pending, skatepark: @skatepark, youtube_url: 'https://youtu.be/dQw4w9WgXcQ')

    get skatepark_path(@skatepark)

    assert_response :success
    assert_not_includes response.body, 'previewVideo-0'
  end

  def test_get_show_renders_active_videos_only
    create(:skatepark_video, skatepark: @skatepark, youtube_url: 'https://youtu.be/dQw4w9WgXcQ')
    create(:skatepark_video, :pending, skatepark: @skatepark, youtube_url: 'https://youtu.be/00000000001')

    get skatepark_path(@skatepark)

    assert_response :success
    assert_includes response.body, 'previewVideo-0'
    assert_not_includes response.body, 'previewVideo-1'
  end

  def test_get_available_cities_returns_sorted_cities_for_country
    Rails.cache.clear
    create(:skatepark, city_geoname_id: 264_371)
    create(:skatepark, city_geoname_id: 734_077)

    get '/available_cities', params: { country_code: 'GR' }, as: :turbo_stream

    assert_equal [264_371, 734_077], assigns(:cities).pluck('id')
    assert_includes response.body, 'Thessaloniki'
  end

  def test_get_available_cities_returns_localized_names
    Rails.cache.clear
    create(:skatepark, city_geoname_id: 264_371)

    get '/available_cities', params: { country_code: 'GR', locale: 'el' }, as: :turbo_stream

    assert_includes response.body, 'Αθήνα'
  end

  def test_get_available_cities_returns_turbo_stream_with_country_code
    Rails.cache.clear
    create(:skatepark, city_geoname_id: 264_371)

    get '/available_cities', params: { country_code: 'GR' }, as: :turbo_stream

    assert_response :success
    assert_match(/turbo-stream/, response.content_type)
    assert_includes response.body, 'turbo-stream'
    assert_includes response.body, 'city_select'
  end

  def test_get_available_cities_accepts_country_code_path_segment
    Rails.cache.clear
    create(:skatepark, city_geoname_id: 264_371)

    get '/available_cities/GR', as: :turbo_stream

    assert_equal [264_371], assigns(:cities).pluck('id')
  end

  def test_get_available_cities_filters_cities_by_selected_country
    Rails.cache.clear
    create(:skatepark, city_geoname_id: 264_371)
    create(:skatepark, :us_location)

    get '/available_cities', params: { country_code: 'US' }, as: :turbo_stream
    city_ids = assigns(:cities).pluck('id')

    assert_includes city_ids, 5_368_361
    assert_not_includes city_ids, 264_371
  end

  def test_get_available_cities_returns_empty_cities_turbo_stream_without_country_code
    get '/available_cities', as: :turbo_stream

    assert_response :success
    assert_equal [], assigns(:cities)
  end

  def test_get_available_cities_returns_empty_cities_turbo_stream_with_invalid_country_code
    get '/available_cities', params: { country_code: 'ZZ' }, as: :turbo_stream

    assert_response :success
    assert_match(/turbo-stream/, response.content_type)
    assert_equal [], assigns(:cities)
    assert_includes response.body, 'disabled'
  end

  def test_get_index_has_its_own_title_description_and_heading
    get skateparks_path

    assert_select 'title', 'All Skateparks in Greece & Worldwide | Skateparks.gr'
    assert_select 'h1', 'All skateparks in Greece & worldwide'
    assert_equal I18n.t('skateparks.index.meta_description'), assigns(:meta_description)
  end

  def test_get_index_metadata_names_the_filtered_country
    get skateparks_path(country_code: 'GR')

    assert_select 'title', 'Skateparks in Greece | Skateparks.gr'
    assert_select 'h1', 'Skateparks in Greece'
  end

  def test_get_index_metadata_names_the_filtered_city_with_english_social_title
    get skateparks_path(country_code: 'GR', city_id: 264_371, locale: :el)

    assert_select 'title', 'Skateparks Αθήνα, Ελλάδα | Skateparks.gr'
    assert_select 'meta[property="og:title"][content=?]', 'Skateparks in Athens, Greece | Skateparks.gr'
  end

  def test_get_index_metadata_ignores_unknown_locations
    get skateparks_path(country_code: 'ZZ', city_id: '1')

    assert_equal I18n.t('skateparks.index.title'), assigns(:title)
  end

  def test_get_index_returns_success_with_invalid_country_code
    get skateparks_path(country_code: 'ZZ')

    assert_response :success
    assert_equal [], assigns(:cities)
  end

  def test_index_renders_styled_pagination_on_the_first_page
    paginate_index_with_one_per_page
    create(:skatepark)

    get skateparks_path

    assert_response :success
    assert_select "nav[aria-label='#{I18n.t('views.pagination.aria_label')}']"
    assert_select "[aria-current='page']", text: '1'
    assert_select 'a[rel=next]'
    assert_select 'a[rel=prev]', count: 0
  end

  def test_index_pagination_nav_is_a_focusable_skip_link_target
    paginate_index_with_one_per_page
    create(:skatepark)

    get skateparks_path

    assert_select 'nav#skatepark-pagination[tabindex="-1"]'
  end

  def test_index_leaves_room_for_focus_rings_inside_pagination
    paginate_index_with_one_per_page
    create(:skatepark)

    get skateparks_path

    assert_select 'nav ul.gap-2.p-2'
  end

  def test_index_renders_skip_link_to_pagination
    paginate_index_with_one_per_page
    create(:skatepark)

    get skateparks_path

    assert_select 'a.skip-link[href="#skatepark-pagination"]', text: I18n.t('skip_to_pagination')
  end

  def test_index_renders_greek_skip_link_to_pagination
    paginate_index_with_one_per_page
    create(:skatepark)

    get skateparks_path(locale: :el)

    assert_select 'a.skip-link[href="#skatepark-pagination"]', text: I18n.t('skip_to_pagination', locale: :el)
  end

  def test_index_omits_skip_link_when_results_fit_on_one_page
    get skateparks_path

    assert_response :success
    assert_select 'a.skip-link', count: 0
  end

  def test_index_disables_previous_control_on_the_first_page
    paginate_index_with_one_per_page
    create(:skatepark)

    get skateparks_path

    assert_select "button[disabled][aria-label='#{I18n.t('views.pagination.previous')}']"
    assert_select "[aria-current='page'].bg-white"
    assert_select 'nav ul.rounded-lg.border'
  end

  def test_index_links_previous_and_next_on_a_middle_page
    paginate_index_with_one_per_page
    create_list(:skatepark, 2)

    get skateparks_path(page: 2)

    assert_response :success
    assert_select 'a[rel=prev]'
    assert_select 'a[rel=next]'
    assert_select "[aria-current='page']", text: '2'
  end

  def test_index_disables_next_control_on_the_last_page
    paginate_index_with_one_per_page
    create(:skatepark)

    get skateparks_path(page: 2)

    assert_select 'a[rel=prev]'
    assert_select 'a[rel=next]', count: 0
    assert_select "button[disabled][aria-label='#{I18n.t('views.pagination.next')}']"
    assert_select "[aria-current='page']", text: '2'
  end

  def test_index_omits_pagination_when_results_fit_on_one_page
    get skateparks_path

    assert_response :success
    assert_select "nav[aria-label='#{I18n.t('views.pagination.aria_label')}']", count: 0
  end

  def test_index_pagination_uses_greek_labels_and_keeps_locale
    paginate_index_with_one_per_page
    create(:skatepark)

    get skateparks_path(locale: :el)

    assert_select "nav[aria-label='#{I18n.t('views.pagination.aria_label', locale: :el)}']"
    assert_select "a[rel=next][href*='locale=el']"
    assert_select "button[disabled][aria-label='#{I18n.t('views.pagination.previous', locale: :el)}']"
  end

  def test_english_language_link_drops_locale_on_greek_page
    get skateparks_path(locale: :el, country_code: 'GR')

    assert_select 'nav[aria-label="Language selector"] a[href=?]', '/skateparks?country_code=GR', text: 'English'
  end

  def test_index_filter_forms_omit_locale_for_default_locale
    get skateparks_path

    assert_select 'input[type=hidden][name=locale][disabled]', count: 2
  end

  def test_index_filter_forms_send_locale_for_non_default_locale
    get skateparks_path(locale: :el)

    assert_select 'input[type=hidden][name=locale][value=el]:not([disabled])', count: 2
  end

  private

  def assert_skatepark_not_found
    assert_response :not_found
    assert_select 'h1', I18n.t('skateparks.not_found_title')
    assert_select 'meta[name="robots"][content="noindex"]'
    assert_select "main a[href='#{skateparks_path}']"
  end

  def get_on_apex_host(path)
    Rails.configuration.x.stubs(:canonical_host).returns('www.skateparks.gr')
    host! 'skateparks.gr'
    get path

    assert_response :success
  end

  def json_ld_urls
    schemas = JSON.parse(css_select('script[type="application/ld+json"]').first.text)
    schemas.flat_map { |schema| schema.values_at('@id', 'url') }.compact
  end

  def paginate_index_with_one_per_page
    Kaminari.config.stubs(:default_per_page).returns(1)
  end

  def create_us_skatepark(name:, lat:, lng:)
    create(
      :skatepark,
      :us_location,
      name_en: name,
      name_el: name,
      lat: lat,
      lng: lng
    )
  end

  def capture_sql_queries(&)
    queries = []
    callback = lambda do |_name, _started, _finished, _unique_id, payload|
      sql = payload[:sql]
      next if payload[:name] == 'SCHEMA' || payload[:cached]
      next if sql.match?(/\A(?:BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE SAVEPOINT)/)

      queries << sql.squish
    end

    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record', &)

    queries
  end

  def count_matching_queries(queries, pattern)
    queries.count { |query| query.match?(pattern) }
  end
end
