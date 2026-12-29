require 'test_helper'

class SkateparkTest < ActiveSupport::TestCase
  def test_requires_name_to_be_present
    skatepark = build(:skatepark)
    skatepark.name = nil

    assert_not skatepark.save
  end

  def test_requires_english_name_regardless_of_current_locale
    skatepark = build(:skatepark, name_en: nil)

    I18n.with_locale(:el) do
      assert_not skatepark.valid?
      assert_predicate skatepark.errors[:name_en], :present?
    end
  end

  def test_requires_cover_image_to_be_present
    skatepark = build(:skatepark)
    skatepark.cover_image = nil

    assert_not skatepark.save
  end

  def test_requires_lat_to_be_present
    skatepark = build(:skatepark)
    skatepark.lat = nil

    assert_not skatepark.save
  end

  def test_requires_lng_to_be_present
    skatepark = build(:skatepark)
    skatepark.lng = nil

    assert_not skatepark.save
  end

  def test_requires_description_to_be_present
    skatepark = build(:skatepark)
    skatepark.description = nil

    assert_not skatepark.save
  end

  def test_requires_city_geoname_id_to_be_present
    skatepark = build(:skatepark, city_geoname_id: nil)

    assert_not skatepark.save
    assert_includes skatepark.errors[:city_geoname_id], "can't be blank"
  end

  def test_requires_at_least_2_images_to_be_present
    skatepark = build(:skatepark, skatepark_images_count: 1)

    assert_not skatepark.save
  end

  def test_rejects_duplicate_new_image_contents
    skatepark = create(:skatepark)
    duplicate_image = skatepark.skatepark_images.build(position: 3)

    duplicate_image.image.attach(
      Rack::Test::UploadedFile.new(
        Rails.root.join('test/fixtures/files/sample_image1.jpg'),
        'image/jpeg'
      )
    )

    assert_not skatepark.valid?
    assert_includes skatepark.errors[:skatepark_images], 'This image has already been uploaded'
  end

  def test_allows_new_image_with_existing_filename_but_different_content
    skatepark = create(:skatepark)
    new_image = skatepark.skatepark_images.build(position: 3)

    new_image.image.attach(
      Rack::Test::UploadedFile.new(
        Rails.root.join('test/fixtures/files/sample_image2.jpg'),
        'image/jpeg',
        original_filename: 'sample_image1.jpg'
      )
    )

    assert_predicate skatepark, :valid?, skatepark.errors.full_messages.to_sentence
  end

  def test_allows_same_image_content_on_different_skateparks
    create(:skatepark)
    skatepark = build(:skatepark)

    assert_predicate skatepark, :valid?, skatepark.errors.full_messages.to_sentence
  end

  def test_rejects_duplicate_video_urls
    skatepark = create(:skatepark)
    create(:skatepark_video, skatepark: skatepark, youtube_url: 'https://youtu.be/dQw4w9WgXcQ')
    skatepark.skatepark_videos.build(position: 2, youtube_url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ')

    assert_not skatepark.valid?
    assert_includes skatepark.errors[:skatepark_videos], 'https://youtu.be/dQw4w9WgXcQ has already been added'
  end

  def test_allows_active_video_when_rejected_video_has_same_url
    skatepark = create(:skatepark)
    create(:skatepark_video, :rejected, skatepark: skatepark, youtube_url: 'https://youtu.be/dQw4w9WgXcQ')
    skatepark.skatepark_videos.build(position: 2, youtube_url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ')

    assert_predicate skatepark, :valid?
  end

  def test_requires_status_to_be_present_and_valid
    skatepark = build(:skatepark, status: nil)

    assert_not skatepark.save

    skatepark.status = :published

    assert skatepark.save
  end

  def test_generates_slug_based_on_name
    skatepark = build(:skatepark, name_en: 'Test Skatepark', name_el: 'Test Skatepark')
    skatepark.save

    assert_equal 'test-skatepark', skatepark.slug
  end

  def test_popular_scope_excludes_unpublished_skateparks
    published = create(:skatepark)
    draft = create(:skatepark, :draft)
    create(:popular_skatepark, skatepark: published)
    create(:popular_skatepark, skatepark: draft)

    assert_equal [published], Skatepark.popular.to_a
  end

  def test_updates_slug_when_name_changes
    skatepark = create(:skatepark, name_en: 'Test Skatepark', name_el: 'Test Skatepark')
    skatepark.update(name_en: 'Updated Name')

    assert_equal 'updated-name', skatepark.slug
  end

  def test_location_name_combines_city_region_and_country
    skatepark = build(:skatepark)

    assert_equal 'Athens, Attica, Greece', skatepark.location_name
  end

  def test_location_name_can_include_country_flag
    skatepark = build(:skatepark)

    assert_equal "Athens, Attica, Greece #{ISO3166::Country['GR'].emoji_flag}", skatepark.location_name(with_flag: true)
  end

  def test_location_name_localizes_city_region_and_country
    skatepark = build(:skatepark)

    I18n.with_locale(:el) do
      assert_equal 'Αθήνα, Αττική, Ελλάδα', skatepark.location_name
    end
  end

  def test_city_name_uses_the_localized_dataset_name
    skatepark = build(:skatepark)

    assert_equal 'Athens', skatepark.city_name

    I18n.with_locale(:el) do
      assert_equal 'Αθήνα', skatepark.city_name
    end
  end

  def test_clears_city_filter_cache_when_city_changes
    skatepark = create(:skatepark)
    Rails.cache.write('skateparks_cities_GR', [skatepark.city_geoname_id])

    skatepark.update!(city_geoname_id: 734_077)

    assert_nil Rails.cache.read('skateparks_cities_GR')
  end

  def test_returns_correct_format_in_to_param
    skatepark = create(:skatepark, :us_location,
                       name_en: 'Chicago Skate Park',
                       name_el: 'Chicago Skate Park',
                       city_geoname_id: 4_887_398,
                       lat: 41.8819,
                       lng: -87.6231)

    assert_equal "#{skatepark.id}-chicago-skate-park", skatepark.to_param
  end

  def test_supports_near_scope_from_geocoder
    assert_respond_to Skatepark, :near
  end

  def test_near_scope_returns_skateparks_within_radius
    nearby = create(:skatepark, lat: 37.98, lng: 23.73)
    faraway = create(:skatepark, lat: 40.63, lng: 22.94)

    results = Skatepark.near([37.97, 23.72], 5, units: :km)

    assert_includes results, nearby
    assert_not_includes results, faraway
  end

  def test_orders_skatepark_videos_by_position
    skatepark = create(:skatepark)

    create(:skatepark_video, skatepark: skatepark, position: 2, youtube_url: 'https://youtu.be/dQw4w9WgXcQ')
    create(:skatepark_video, skatepark: skatepark, position: 1, youtube_url: 'https://youtu.be/9bZkp7q19f0')

    assert_equal [1, 2], skatepark.reload.skatepark_videos.pluck(:position)
  end

  def test_accepts_nested_skatepark_video_attributes_for_destruction
    skatepark = create(:skatepark)
    skatepark_video = create(:skatepark_video, skatepark: skatepark)

    skatepark.assign_attributes(
      skatepark_videos_attributes: {
        '0' => { id: skatepark_video.id, _destroy: '1' },
      }
    )

    assert_predicate skatepark.skatepark_videos.find { |video|
      video.id == skatepark_video.id
    }, :marked_for_destruction?
  end

  def test_seo_title_falls_back_to_localized_template
    skatepark = create(:skatepark, name_en: 'Ilioupoli', name_el: 'Ηλιούπολη')

    I18n.with_locale(:en) do
      assert_equal 'Ilioupoli Skatepark | Skateparks.gr', skatepark.seo_title
    end
    I18n.with_locale(:el) do
      assert_equal 'Skatepark Ηλιούπολη | Skateparks.gr', skatepark.seo_title
    end
  end

  def test_seo_title_template_follows_mobility_locale
    skatepark = create(:skatepark, name_en: 'Ilioupoli', name_el: 'Ηλιούπολη')

    I18n.with_locale(:el) do
      title = Mobility.with_locale(:en) { skatepark.seo_title }

      assert_equal 'Ilioupoli Skatepark | Skateparks.gr', title
    end
  end

  def test_seo_title_does_not_repeat_skatepark
    skatepark = create(:skatepark, name_en: 'Acharnes Skatepark')

    I18n.with_locale(:en) do
      assert_equal 'Acharnes Skatepark | Skateparks.gr', skatepark.seo_title
    end
  end

  def test_seo_title_uses_meta_title_override
    skatepark = create(:skatepark, meta_title_en: 'Custom SEO Title')

    I18n.with_locale(:en) do
      assert_equal 'Custom SEO Title', skatepark.seo_title
    end
  end

  def test_seo_description_uses_meta_description_override_verbatim
    skatepark = create(:skatepark, meta_description_en: 'Short custom description.')

    I18n.with_locale(:en) do
      assert_equal 'Short custom description.', skatepark.seo_description
    end
  end

  def test_orders_most_popular_by_visits_count_desc_then_name_asc
    alpha = create(:skatepark, name_en: 'Alpha Park', name_el: 'Alpha Park', visits_count: 10)
    zeta = create(:skatepark, name_en: 'Zeta Park', name_el: 'Zeta Park', visits_count: 10)
    beta = create(:skatepark, name_en: 'Beta Park', name_el: 'Beta Park', visits_count: 25)

    assert_equal [beta.id, alpha.id, zeta.id], Skatepark.most_popular.pluck(:id)
  end

  def test_orders_newest_by_created_at_desc_then_id_desc
    older = create(:skatepark, created_at: 2.days.ago)
    newer = create(:skatepark, created_at: 1.day.ago)

    assert_equal [newer.id, older.id], Skatepark.newest.pluck(:id)
  end

  def test_seo_description_truncates_long_body_copy
    long_description = ('Word ' * 80).to_s
    skatepark = create(:skatepark, description_en: long_description)

    I18n.with_locale(:en) do
      assert_operator skatepark.seo_description.length, :<=, 160
      assert_not_equal skatepark.description.to_plain_text.squish, skatepark.seo_description
    end
  end
end
