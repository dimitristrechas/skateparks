class Skatepark < ApplicationRecord # rubocop:disable Metrics/ClassLength
  extend Mobility
  include SkateparkVideoUrlUniqueness

  translates :name, type: :string
  translates :description, backend: :action_text
  translates :meta_title, type: :string
  translates :meta_description, type: :string
  has_many :skatepark_images, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :skatepark
  accepts_nested_attributes_for :skatepark_images, allow_destroy: true
  has_many :skatepark_videos, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :skatepark
  accepts_nested_attributes_for :skatepark_videos, allow_destroy: true
  has_many :active_skatepark_videos, -> { active.ordered }, # rubocop:disable Rails/HasManyOrHasOneDependent -- destroyed via skatepark_videos
           class_name: 'SkateparkVideo', inverse_of: :skatepark
  has_many :proposed_skatepark_videos, class_name: 'SkateparkVideo', foreign_key: :proposed_skatepark_id,
                                       inverse_of: :proposed_skatepark, dependent: :nullify
  has_one :popular_skatepark, dependent: :destroy
  has_one_attached :cover_image
  reverse_geocoded_by :lat, :lng
  # has_one_attached :cover_image do |attachable|
  #   attachable.variant(:thumb,
  #                      resize_and_pad: [1200, 900],
  #                      format: :webp,
  #                      saver: { strip: true, quality: 80, interlace: true },
  #                      preprocessed: true
  #                     )
  # end

  enum :status, { draft: 0, published: 1, archived: 2 }

  scope :latest, -> { published.order(created_at: :desc).limit(3) }
  scope :popular, -> { published.joins(:popular_skatepark).merge(PopularSkatepark.all) }
  scope :available_for_popular, -> { where.not(id: PopularSkatepark.select(:skatepark_id)) }
  scope :most_popular, -> { order(visits_count: :desc).i18n.order(:name).order(id: :asc) }
  scope :newest, -> { order(created_at: :desc, id: :desc) }
  scope :filter_by_status, ->(status) { statuses.key?(status.to_s) ? where(status: status.to_s) : all }
  scope :search_by_name, lambda { |query|
    sanitized = query.to_s.strip
    next all if sanitized.blank?

    pattern = "%#{sanitize_sql_like(sanitized)}%"
    matching_ids = Mobility::Backends::ActiveRecord::KeyValue::StringTranslation
                   .where(translatable_type: 'Skatepark', key: 'name', locale: %w[en el])
                   .where('value ILIKE ?', pattern)
                   .select(:translatable_id)

    where(id: matching_ids)
  }

  def self.homepage_cache_version
    connection_pool.migration_context.current_version
  end

  def self.homepage_latest_cache_key
    [:skateparks_latest, homepage_cache_version]
  end

  def self.homepage_popular_cache_key
    [:skateparks_popular, homepage_cache_version]
  end

  def self.clear_homepage_caches
    Rails.cache.delete(homepage_latest_cache_key)
    Rails.cache.delete(homepage_popular_cache_key)
  end

  validates :name_en, presence: true
  validates :cover_image, presence: true
  validates :lat, presence: true
  validates :lng, presence: true
  validates :description_en, presence: true
  validates :status, presence: true, inclusion: { in: statuses.keys }
  validates :country_code, presence: true, inclusion: { in: ISO3166::Country.codes }
  validates :city_geoname_id, presence: true
  validate :minimum_skatepark_images
  validate :unique_uploaded_image_checksums

  before_validation :set_slug
  after_destroy :clear_countries_cache, :clear_location_caches
  after_save :clear_countries_cache, :clear_location_caches
  after_commit :clear_homepage_caches

  def to_param
    "#{id}-#{slug}"
  end

  def country
    ISO3166::Country[country_code]
  end

  def city
    CityDataset.find(country_code, city_geoname_id) if city_geoname_id.present?
  end

  def city_name
    CityDataset.localized_name(city) if city
  end

  def region_name
    CityDataset.region_name(city, country) if city
  end

  def location_name(with_flag: false)
    country_label = [translated_country_name, (country&.emoji_flag if with_flag)].compact_blank.join(' ')
    [city_name, region_name, country_label].compact_blank.join(', ')
  end

  def seo_title
    return meta_title if meta_title.present?
    return "#{name} | Skateparks.gr" if name.to_s.match?(/skate\s?park/i)

    # Mobility.with_locale leaves I18n.locale unchanged.
    I18n.t('skatepark.default_seo_title', name: name, locale: Mobility.locale)
  end

  def seo_description
    meta_description.presence || truncated_plain_description
  end

  def truncated_plain_description(max_length: 160)
    text = description.to_plain_text.squish
    return text if text.length <= max_length

    text.truncate(max_length, separator: /\s/, omission: '…')
  end

  private

  def translated_country_name
    country&.translation(I18n.locale) || country_code
  end

  def minimum_skatepark_images
    valid_images_count = skatepark_images.reject(&:marked_for_destruction?).count do |skatepark_image|
      skatepark_image.image.attached?
    end

    return if valid_images_count >= 2

    errors.add(:skatepark_images, :minimum_images)
  end

  def unique_uploaded_image_checksums
    return if duplicate_uploaded_image_checksums.empty?

    errors.add(:skatepark_images, :duplicate_image)
  end

  def duplicate_uploaded_image_checksums
    active_skatepark_images
      .group_by { |skatepark_image| skatepark_image.image.blob.checksum }
      .filter_map do |checksum, image_records|
        next if checksum.blank? || image_records.one?
        next unless image_records.any?(&:new_record?)

        checksum
      end
  end

  def active_skatepark_images
    skatepark_images.reject(&:marked_for_destruction?).select do |skatepark_image|
      skatepark_image.image.attached?
    end
  end

  def set_slug
    self.slug = name_en.to_s.parameterize
  end

  def clear_countries_cache
    return unless destroyed? || saved_change_to_country_code? || saved_change_to_status?

    Rails.cache.delete('skateparks_countries')
  end

  def clear_location_caches
    return unless location_cache_changed?

    clear_location_cache(country_code)
    clear_location_cache(country_code_before_last_save)
  end

  def location_cache_changed?
    destroyed? || saved_change_to_country_code? || saved_change_to_city_geoname_id? || saved_change_to_status?
  end

  def clear_location_cache(code)
    return if code.blank?

    Rails.cache.delete("skateparks_cities_#{code}")
  end

  def clear_homepage_caches
    self.class.clear_homepage_caches
  end
end
