module SitemapLocaleHelper
  DEFAULT_HOST = 'https://www.skateparks.gr'.freeze

  def add_localized(path, **options)
    alternates = I18n.available_locales.map do |locale|
      { href: localized_url(path, locale: locale), lang: locale.to_s }
    end
    alternates << { href: localized_url(path, locale: I18n.default_locale), lang: 'x-default' }

    I18n.available_locales.each do |locale|
      add localized_path(path, locale: locale), options.merge(alternates: alternates)
    end
  end

  def localized_url(path, locale:)
    "#{DEFAULT_HOST}#{localized_path(path, locale: locale)}"
  end

  def localized_path(path, locale:)
    return path if locale.to_sym == I18n.default_locale

    "#{path}?locale=#{locale}"
  end
end
