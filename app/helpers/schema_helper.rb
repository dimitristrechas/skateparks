module SchemaHelper
  def json_ld_schema(skatepark: nil, skateparks: nil, title: nil, meta_description: nil, meta_image: nil)
    schemas = []
    schemas << organization_schema
    schemas << website_schema

    case "#{controller_name}##{action_name}"
    when 'skateparks#show'
      schemas << skatepark_schema(skatepark) if skatepark
    when 'skateparks#index'
      schemas << collection_page_schema(skateparks, title: title, meta_description: meta_description)
    else
      schemas << webpage_schema(title: title, meta_description: meta_description, meta_image: meta_image)
    end

    content_tag :script, schemas.to_json.html_safe, type: 'application/ld+json' # rubocop:disable Rails/OutputSafety
  end

  private

  def organization_schema
    {
      '@context': 'https://schema.org',
      '@type': 'Organization',
      name: 'skateparks.gr',
      url: root_url(**canonical_url_options),
      description: t('application.meta_description'),
      sameAs: [
        # Social media URLs here
      ],
    }
  end

  def website_schema
    {
      '@context': 'https://schema.org',
      '@type': 'WebSite',
      '@id': "#{root_url(**canonical_url_options)}#website",
      name: 'skateparks.gr',
      url: root_url(**canonical_url_options),
      description: t('application.meta_description'),
      inLanguage: I18n.available_locales.map(&:to_s),
    }
  end

  def webpage_schema(title: nil, meta_description: nil, meta_image: nil)
    {
      '@context': 'https://schema.org',
      '@type': 'WebPage',
      '@id': url_for(only_path: false, **canonical_url_options),
      name: title.presence || t('application.title'),
      description: meta_description.presence || t('application.meta_description'),
      image: meta_image.presence || image_url('logo-og.png'),
      url: url_for(only_path: false, **canonical_url_options),
      isPartOf: {
        '@id': "#{root_url(**canonical_url_options)}#website",
      },
    }
  end

  def skatepark_schema(skatepark)
    schema = {
      '@context': 'https://schema.org',
      '@type': 'SportsActivityLocation',
      '@id': skatepark_url(skatepark, **canonical_url_options),
      name: skatepark.seo_title,
      description: skatepark.seo_description,
      url: skatepark_url(skatepark, **canonical_url_options),
      image: skatepark_schema_images(skatepark),
    }

    schema[:geo] = skatepark_schema_geo(skatepark) if skatepark.lat.present? && skatepark.lng.present?
    schema[:address] = skatepark_schema_address(skatepark) if skatepark.country_code.present?

    schema
  end

  def skatepark_schema_images(skatepark)
    images = [skatepark.cover_image&.url].compact
    images += skatepark.skatepark_images.filter_map do |skatepark_image|
      skatepark_image.image.url if skatepark_image.image.attached?
    end
    images.first(5)
  end

  def skatepark_schema_geo(skatepark)
    {
      '@type': 'GeoCoordinates',
      latitude: skatepark.lat,
      longitude: skatepark.lng,
    }
  end

  def skatepark_schema_address(skatepark)
    address = {
      '@type': 'PostalAddress',
      addressCountry: skatepark.country_code,
    }

    city = skatepark.city
    return address unless city

    address[:addressLocality] = CityDataset.localized_name(city)
    address[:addressRegion] = CityDataset.region_name(city, skatepark.country)

    address.compact_blank
  end

  def collection_page_schema(skateparks, title: nil, meta_description: nil)
    {
      '@context': 'https://schema.org',
      '@type': 'CollectionPage',
      '@id': skateparks_url(**canonical_url_options),
      name: title.presence || 'Skateparks',
      description: meta_description.presence || t('application.meta_description'),
      url: skateparks_url(**canonical_url_options),
      isPartOf: {
        '@id': "#{root_url(**canonical_url_options)}#website",
      },
      mainEntity: {
        '@type': 'ItemList',
        numberOfItems: skateparks.respond_to?(:total_count) ? skateparks.total_count : skateparks&.size,
      },
    }
  end
end
