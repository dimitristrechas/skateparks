module SkateparkIndexMetadata
  extend ActiveSupport::Concern

  private

  def set_index_metadata
    @heading = index_copy(:heading)
    @title = index_copy(:title)
    @meta_description = index_copy(:meta_description)

    I18n.with_locale(I18n.default_locale) do
      @social_title = index_copy(:title)
      @social_description = index_copy(:meta_description)
    end
  end

  def index_copy(key)
    location = index_location_name
    return t("skateparks.index.#{key}") if location.blank?

    t("skateparks.index.location_#{key}", location: location)
  end

  def index_location_name
    country = ISO3166::Country[params[:country_code].to_s]
    return if country.nil?

    [index_city_name(country), country.translation(I18n.locale) || country.alpha2].compact_blank.join(', ')
  end

  def index_city_name(country)
    return unless city_filter?

    city_id = params[:city_id]
    city = CityDataset.find(country.alpha2, city_id.to_s)
    CityDataset.localized_name(city) if city
  end
end
